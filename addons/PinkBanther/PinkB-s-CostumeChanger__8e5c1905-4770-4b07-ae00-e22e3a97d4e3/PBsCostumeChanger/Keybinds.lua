-- The "Add to costume wheel" button on the Collections screen and on the Inventory screen.
--
-- A gamepad screen's buttons are a table of rows that the client reads each time it puts them on the strip. This
-- appends one row to the table of the collectibles list (GAMEPAD_COLLECTIONS_BOOK.collectionKeybindStripDescriptor)
-- and one to the table of the item list (GAMEPAD_INVENTORY.itemFilterKeybindStripDescriptor). Nothing of the client's
-- is wrapped, replaced or called to do it; data is not code.
--
-- WHICH BUTTON: UI_SHORTCUT_QUINARY, the action that neither table uses (Collections uses primary, secondary,
-- tertiary, quaternary and both stick clicks; the item list the same). The client's own gamepad screens use it (the
-- mail inbox, skills, timed activities), so it has a button; the strip draws which one. Two rows on one key in one
-- table trip an assert that takes the first away, so when another add-on already has it the row is NOT added and
-- /pbcos status says so.
--
-- WHEN: the inventory builds its tables the first time it is shown (OnDeferredInitialize), so the rows are added on the
-- scene's SHOWING state, after the client's own callback (it registered first), and re-checked at every opening.
--
-- The rows' callbacks never show a scene, a dialog or a list: a client screen built from an add-on frame stays untrusted,
-- and the Use button of the inventory would be what breaks. So the button registers into the first empty entry (and
-- takes off when pressed again); arranging is done in the settings panel. After a press the strip is asked to read the
-- rows again (UpdateKeybindButtonGroup), which re-reads names and visibility on the buttons that are there and creates
-- no callback.

local A, S = PBS_COSTUME_CHANGER, PBS_COSTUME_CHANGER_STRINGS

local KEYBIND = "UI_SHORTCUT_QUINARY"
A.KEYBIND = KEYBIND

-- ---------------------------------------------------------------------------------------
-- What the list's cursor is on
-- ---------------------------------------------------------------------------------------

local function CollectionsTarget()
	local book = GAMEPAD_COLLECTIONS_BOOK
	local current = book and book.currentList
	if not current or current ~= book.collectionList or book.pendingUtilityWheelCollectibleData then
		return nil
	end
	local data = current.list:GetTargetData()
	-- the list also holds entries that are not collectibles ("random mount", "default")
	if not data or type(data.GetId) ~= "function" or (data.IsInstanceOf and ZO_CollectibleData and not data:IsInstanceOf(ZO_CollectibleData)) then
		return nil
	end
	return A:CollectibleCostume(data:GetId())
end

local function InventoryTarget()
	local inventory = GAMEPAD_INVENTORY
	local list = inventory and inventory.itemList
	if not list or inventory:GetCurrentList() ~= list then
		return nil
	end
	local data = list:GetTargetData()
	if not data or (data.bagId ~= BAG_BACKPACK and data.bagId ~= BAG_WORN) then
		return nil
	end
	return A:ItemCostume(data.bagId, data.slotIndex)
end

A.screens = {
	{
		key = "collections",
		scene = function()
			return GAMEPAD_COLLECTIONS_BOOK_SCENE
		end,
		descriptor = function()
			return GAMEPAD_COLLECTIONS_BOOK and GAMEPAD_COLLECTIONS_BOOK.collectionKeybindStripDescriptor
		end,
		target = CollectionsTarget,
	},
	{
		key = "inventory",
		scene = function()
			return GAMEPAD_INVENTORY_ROOT_SCENE
		end,
		descriptor = function()
			return GAMEPAD_INVENTORY and GAMEPAD_INVENTORY.itemFilterKeybindStripDescriptor
		end,
		target = InventoryTarget,
	},
}

-- The costume under the cursor. An error in here must never reach the client's strip.
local function Target(screen)
	local ok, costume = pcall(screen.target)
	if not ok then
		screen.errors = (screen.errors or 0) + 1
		screen.lastError = tostring(costume)
		return nil
	end
	return costume
end

-- ---------------------------------------------------------------------------------------
-- The row
-- ---------------------------------------------------------------------------------------

local function MakeRow(screen, descriptor)
	return {
		pbcc = true, -- how our own row is recognised at the next opening
		alignment = KEYBIND_STRIP_ALIGN_LEFT,
		order = 3000, -- after the client's rows
		keybind = KEYBIND,
		name = function()
			local costume = Target(screen)
			local at = costume and A:IndexOf(costume)
			if at then
				return string.format(S.keyRemove, at)
			end
			return costume and A.sv.otherLooks and not A:LookKind(costume) and S.keyAddLooks or S.keyAdd
		end,
		-- a hidden button's key is not handled, so this is also what keeps the button off everything else
		visible = function()
			return Target(screen) ~= nil
		end,
		enabled = function()
			local costume = Target(screen)
			if costume and not A:IndexOf(costume) and not A:FreeIndex() then
				return false, string.format(S.keyFull, A:SlotCount())
			end
			return true
		end,
		callback = function()
			local costume = Target(screen)
			if not costume then
				return
			end
			screen.presses = (screen.presses or 0) + 1
			if A:ToggleCostume(costume) and PlaySound and SOUNDS then
				PlaySound(SOUNDS.DEFAULT_CLICK)
			end
			if KEYBIND_STRIP and KEYBIND_STRIP.UpdateKeybindButtonGroup then
				pcall(KEYBIND_STRIP.UpdateKeybindButtonGroup, KEYBIND_STRIP, descriptor)
			end
		end,
	}
end

-- Put the row into a screen's table, once. Returns true when it is there.
function A:AddRow(screen)
	local descriptor = screen.descriptor()
	if type(descriptor) ~= "table" then
		screen.state = screen.opened and "no button table on this screen" or "waiting for the screen to be opened"
		return false
	end
	for _, row in ipairs(descriptor) do
		if type(row) == "table" and (row.keybind == KEYBIND or row.gamepadPreferredKeybind == KEYBIND) then
			screen.state = row.pbcc and "added" or "the button is taken by another add-on"
			return row.pbcc == true
		end
	end
	descriptor[#descriptor + 1] = MakeRow(screen, descriptor)
	screen.state = "added"
	return true
end

-- At every activation: the scenes exist by then. Registered once per scene.
function A:InitKeybinds()
	for _, screen in ipairs(self.screens) do
		local scene = screen.scene()
		if not scene or type(scene.RegisterCallback) ~= "function" then
			screen.state = "the screen does not exist"
		elseif not screen.watching then
			screen.watching = true
			screen.state = "waiting for the screen to be opened"
			scene:RegisterCallback("StateChange", function(_, newState)
				if newState == SCENE_SHOWING then
					screen.opened = true
					self:AddRow(screen)
				end
			end)
			-- the Collections screen has its table already
			self:AddRow(screen)
		end
	end
end

function A:KeybindStatusLines()
	local lines = {}
	for _, screen in ipairs(self.screens) do
		lines[#lines + 1] = string.format("%s button (%s): %s; pressed %d%s", screen.key, KEYBIND, tostring(screen.state or "not started"), screen.presses or 0,
			screen.errors and string.format("; errors %d, last: %s", screen.errors, screen.lastError) or "")
	end
	return lines
end

A.MARK("Keybinds")
