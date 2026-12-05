-- Watching the game's own previews (1.0.0).
--
-- The gamepad preview object (ITEM_PREVIEW_GAMEPAD, publicallingames/itempreview/itempreview_shared.lua) keeps what it
-- shows in plain fields: currentPreviewType (ZO_ITEM_PREVIEW_*), currentPreviewTypeObject with that type's parameters
-- (tradingHouseIndex, storeEntryIndex, bag + slot, furnitureId, collectibleId, recipeListIndex + recipeIndex,
-- marketProductId), and previewInEmptyWorld. They are READ every POLL_MS while the game's preview mode is on; no method
-- of the object is called and nothing is written (client code called from an add-on is tainted for good: PB's notes).
--
-- From those parameters the furnishing is found with public C calls (the trader's row link, the bag slot's link, the
-- placed furnishing's own data, ...). The Crown Store owns a separate preview object in the internal GUI.
-- Its two preview scenes are mirrored in the in-game scene manager.
local A, S = PBS_FURNITURE_PREVIEW, PBS_FURNITURE_PREVIEW_STRINGS
local em = EVENT_MANAGER

local POLL_MS = 200
local LINK_DEFAULT = LINK_STYLE_DEFAULT or 0

-- the client's preview types (itempreview_shared.lua), with its numbers when a global is missing
local T = {
	collectibleAsFurniture = ZO_ITEM_PREVIEW_COLLECTIBLE_AS_FURNITURE or 2,
	placedFurniture = ZO_ITEM_PREVIEW_PLACED_FURNITURE or 3,
	provisionerAsFurniture = ZO_ITEM_PREVIEW_PROVISIONER_ITEM_AS_FURNITURE or 4,
	furnitureMarketProduct = ZO_ITEM_PREVIEW_FURNITURE_MARKET_PRODUCT or 5,
	tradingHouse = ZO_ITEM_PREVIEW_TRADING_HOUSE_SEARCH_RESULT or 6,
	store = ZO_ITEM_PREVIEW_STORE_ENTRY or 7,
	inventory = ZO_ITEM_PREVIEW_INVENTORY_ITEM or 10,
}
local KIND_NAME = {}
for name, number in pairs(T) do
	KIND_NAME[number] = name
end

local watch = { info = nil, sessions = 0, polls = 0 }
-- what is shown on the stage when the preview object says nothing (one table: nothing made per poll)
local STAGE_INFO = { key = "stage", kind = 0, kindName = "stage", emptyWorld = true, dataId = 0 }
A.watch = watch

-- Scene names and framing targets from gamepadingamescenes.lua and ingamefragments.lua.
-- The offsets bound the opening between the actual gamepad panels, in UI units from each screen edge.
-- NPC stores use FRAME_TARGET_STORE_GAMEPAD_FRAGMENT and keep the list and tooltip on the left.
local MERCHANT_LAYOUT = { target = 0.8, left = ZO_GAMEPAD_QUADRANT_2_RIGHT_OFFSET, right = -ZO_GAMEPAD_SAFE_ZONE_INSET_X, defaultSide = -1 }
local LAYOUTS = {
	gamepad_store = MERCHANT_LAYOUT,
	gamepad_housing_furniture_scene = { target = 0.5, left = ZO_GAMEPAD_QUADRANT_1_RIGHT_OFFSET, right = ZO_GAMEPAD_QUADRANT_4_LEFT_OFFSET },
	gamepad_market_content_list = { market = true, target = 0.65, left = ZO_GAMEPAD_QUADRANT_2_RIGHT_OFFSET, right = -ZO_GAMEPAD_SAFE_ZONE_INSET_X },
	gamepad_market_preview = { market = true, target = 0.35, left = ZO_GAMEPAD_SAFE_ZONE_INSET_X, right = ZO_GAMEPAD_QUADRANT_4_LEFT_OFFSET },
}

-- The two screen questions, guarded: an error here would count against the watch's five-error stop every poll.
local function SecureRender()
	local wm = WINDOW_MANAGER
	local fn = wm and wm.IsSecureRenderModeEnabled
	if type(fn) ~= "function" then
		return false
	end
	local ok, on = pcall(fn, wm)
	return ok and on == true
end

local function SceneName()
	local sm = SCENE_MANAGER
	local fn = sm and sm.GetCurrentSceneName
	if type(fn) ~= "function" then
		return nil
	end
	local ok, name = pcall(fn, sm)
	return ok and name or nil
end

local function Now()
	return GetFrameTimeMilliseconds and GetFrameTimeMilliseconds() or 0
end

-- An item link that is a furnishing: its data id and name, or nil.
function A:FurnishingOfLink(link)
	if type(link) ~= "string" or link == "" then
		return nil
	end
	local dataId = self:DataIdOfLink(link)
	if dataId == 0 then
		return nil
	end
	local itemType = self:Call("GetItemLinkItemType", link)
	if ITEMTYPE_FURNISHING and itemType ~= nil and itemType ~= ITEMTYPE_FURNISHING then
		return nil -- a plan or the like that carries the furnishing's data id
	end
	return dataId, self:NameOfLink(link)
end

-- What the game's preview shows now, when it is a furnishing: { key, kind, kindName, emptyWorld, dataId, name }
-- or nil and why not.
function A:ReadPreview()
	local preview = ITEM_PREVIEW_GAMEPAD
	if type(preview) ~= "table" then
		return nil, "no preview object"
	end
	local object = preview.currentPreviewTypeObject
	if type(object) ~= "table" then
		return nil, "nothing previewed"
	end
	local kind = preview.currentPreviewType
	local info = { kind = kind, emptyWorld = preview.previewInEmptyWorld == true }
	local link, first, second
	if kind == T.tradingHouse then
		first = object.tradingHouseIndex
		link = self:Call("GetTradingHouseSearchResultItemLink", first, LINK_DEFAULT)
	elseif kind == T.store then
		first = object.storeEntryIndex
		if type(first) ~= "number" or first < 1 then return nil, "no store entry" end
		link = self:Call("GetStoreItemLink", first, LINK_DEFAULT) or ""
	elseif kind == T.inventory then
		first, second = object.bag, object.slot
		link = self:Call("GetItemLink", first, second, LINK_DEFAULT)
	elseif kind == T.provisionerAsFurniture then
		first, second = object.recipeListIndex, object.recipeIndex
		link = self:Call("GetRecipeResultItemLink", first, second, LINK_DEFAULT)
	elseif kind == T.placedFurniture then
		first = object.furnitureId
		local name, _, dataId = self:Call("GetPlacedHousingFurnitureInfo", first)
		info.dataId, info.name = type(dataId) == "number" and dataId or 0, A.CleanName(name)
	elseif kind == T.collectibleAsFurniture then
		first = object.collectibleId
		local dataId = self:Call("GetCollectibleFurnitureDataId", first)
		info.dataId, info.name = type(dataId) == "number" and dataId or 0, A.CleanName(self:Call("GetCollectibleName", first))
	elseif kind == T.furnitureMarketProduct then
		first = object.marketProductId
		info.dataId, info.name = 0, A.CleanName(self:Call("GetMarketProductDisplayName", first))
	else
		return nil, "not a furnishing preview (type " .. tostring(kind) .. ")"
	end
	if first == nil then
		return nil, "type " .. tostring(kind) .. " without its parameters"
	end
	if link ~= nil then
		local dataId, name = self:FurnishingOfLink(link)
		if not dataId then
			return nil, "not a furnishing (" .. tostring(KIND_NAME[kind]) .. ")"
		end
		info.dataId, info.name = dataId, name
		if kind == T.store then second = dataId end -- a refreshed stock list can reuse the selected index
	end
	info.key = string.format("%s:%s:%s", tostring(kind), tostring(first), tostring(second))
	info.kindName = KIND_NAME[kind] or tostring(kind)
	return info
end

function A:WatchTick()
	watch.polls = watch.polls + 1
	local scene = SceneName()
	local layout = LAYOUTS[scene]
	local info, why
	if SecureRender() then
		-- The Crown Store enables this for its scene group. Its renderer excludes add-on controls
		-- even when GetGuiHidden("ingame") is false and a camera probe can see the stage.
		watch.lastSecureScene = scene or "?"
		if layout and layout.market then
			watch.marketScene, watch.marketOnStage = scene, nil
			watch.ingameHidden = self:Call("GetGuiHidden", "ingame")
		end
		why = "secure render mode"
	elseif layout and layout.market then
		-- The in-game preview flags/object need not change when the internal GUI selects a bundle row.
		local onStage = self:OnStage("market")
		watch.marketScene, watch.marketOnStage = scene, onStage
		watch.ingameHidden = self:Call("GetGuiHidden", "ingame")
		if onStage then
			info = STAGE_INFO
		else
			why = "market camera off stage"
		end
	elseif self:Call("GetPreviewModeEnabled") == true and self:Call("IsCurrentlyPreviewing") == true then
		info, why = self:ReadPreview()
		if layout == MERCHANT_LAYOUT then
			-- The merchant's quadrant 3/4 options default previewInEmptyWorld to false,
			-- including for furnishings on the tiled stage. Recheck while the camera moves.
			if info and info.kind == T.store then
				info.emptyWorld = info.emptyWorld or self:OnStage("store")
			else
				layout = nil
			end
		elseif not info and not (ITEM_PREVIEW_GAMEPAD and ITEM_PREVIEW_GAMEPAD.currentPreviewTypeObject) and self:OnStage() then
			info = STAGE_INFO
		end
	else
		why = "no preview"
	end
	if info == STAGE_INFO then
		watch.stagePolls = (watch.stagePolls or 0) + 1
		if layout and layout.market and watch.ingameHidden then
			watch.stageHiddenPolls = (watch.stageHiddenPolls or 0) + 1
		end
	end
	watch.why = not info and why or nil
	if not info then
		if watch.info then
			self:EndWatch()
		end
		return
	end
	if watch.info and watch.info.key == info.key and watch.info.emptyWorld == info.emptyWorld and watch.layout == layout then
		if watch.shown and self.sv.diagnose and self.overlay then
			self.overlay.diag:SetText(table.concat(self:FigureDiagLines(), "\n"))
		end
		return
	end
	-- a furnishing, or another one than before
	if watch.info then
		self:EndWatch()
	end
	watch.info, watch.since, watch.layout = info, Now(), layout
	watch.sessions = watch.sessions + 1
	watch.last = string.format("%s %s [data %d]%s", info.kindName, tostring(info.name), info.dataId or 0, info.emptyWorld and ", empty world" or ", in the world")
	if not info.emptyWorld and not self.sv.inWorld then
		watch.shown = false
		return
	end
	watch.shown = true
	if self.sv.caption or self.sv.diagnose then
		self:ShowOverlay()
	end
	self:ShowFigure()
end

function A:EndWatch()
	if watch.shown then
		self:FigureClosed()
	end
	self:HideFigure()
	self:HideOverlay()
	watch.info, watch.shown, watch.layout = nil, false, nil
end

-- Setting changes take effect on the furnishing shown now.
function A:RefreshWatch()
	if watch.info then
		self:EndWatch()
	end
end

function A:InitWatch()
	if watch.running then
		return
	end
	watch.running = true
	self:CreateFigure() -- its camera probe finds the stage
	em:RegisterForUpdate(self.name .. "Watch", POLL_MS, function()
		local ok, err = pcall(self.WatchTick, self)
		if not ok then
			watch.errors = (watch.errors or 0) + 1
			watch.error = tostring(err)
			if watch.errors >= 5 then
				em:UnregisterForUpdate(self.name .. "Watch")
				watch.running = false
				self:EndWatch()
			end
		end
	end)
end

function A:WatchStatusLine()
	local info = watch.info
	return string.format("watch: %s, polls %d (unnamed stage %d, hidden market polls %d), last market %s (stage %s, GUI hidden %s), previews seen %d, now %s, last %s%s", watch.running and "on" or "off", watch.polls, watch.stagePolls or 0, watch.stageHiddenPolls or 0,
		tostring(watch.marketScene or "-"), tostring(watch.marketOnStage), tostring(watch.ingameHidden), watch.sessions,
		info and (info.kindName .. " " .. tostring(info.name)) or ("- (" .. tostring(watch.why) .. ")"), tostring(watch.last or "-"),
		watch.error and (", error " .. watch.error) or "")
end

-- ---------------------------------------------------------------------------------------
-- The caption: the furnishing's name (when the preview object tells it) and, with "diagnose", the numbers. Top centre:
-- the trader's and the housing browser's preview has a panel on each side.
-- ---------------------------------------------------------------------------------------

function A:CreateOverlay()
	if self.overlay then
		return self.overlay
	end
	local window = WINDOW_MANAGER:CreateTopLevelWindow("PBsFurniturePreviewCaption")
	window:SetDimensions(900, 160)
	window:SetMouseEnabled(false)
	window:SetHidden(true)
	local title = WINDOW_MANAGER:CreateControl("PBsFurniturePreviewCaptionTitle", window, CT_LABEL)
	title:SetFont("ZoFontGamepad34")
	title:SetColor(1, 0.85, 0.95, 1)
	title:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
	title:SetAnchor(TOP, window, TOP, 0, 0)
	title:SetDimensions(900, 44)
	local body = WINDOW_MANAGER:CreateControl("PBsFurniturePreviewCaptionBody", window, CT_LABEL)
	body:SetFont("ZoFontGamepad27")
	body:SetColor(1, 1, 1, 1)
	body:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
	body:SetAnchor(TOP, title, BOTTOM, 0, 4)
	body:SetDimensions(900, 40)
	local diagLabel = WINDOW_MANAGER:CreateControl("PBsFurniturePreviewCaptionDiag", window, CT_LABEL)
	diagLabel:SetFont("ZoFontGamepad27")
	diagLabel:SetColor(1, 1, 0.6, 1)
	diagLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
	diagLabel:SetAnchor(TOP, body, BOTTOM, 0, 8)
	diagLabel:SetDimensions(1000, 220)
	self.overlay = { window = window, title = title, body = body, diag = diagLabel }
	return self.overlay
end

function A:ShowOverlay()
	local info = watch.info
	if not info then
		return
	end
	local o = self:CreateOverlay()
	local layout = watch.layout
	local centerOffset = layout and (layout.left + layout.right) / 2 or 0
	o.window:ClearAnchors()
	o.window:SetAnchor(TOP, GuiRoot, TOP, centerOffset, 40)
	o.title:SetText(self.sv.caption and info.name or "")
	o.body:SetText((self.sv.caption and self.sv.figure) and string.format(S.figureCaption, self.sv.figureHeight / 100, self.sv.ruler and S.rulerCaption or "") or "")
	o.diag:SetText(self.sv.diagnose and table.concat(self:FigureDiagLines(), "\n") or "")
	o.window:SetHidden(false)
end

function A:HideOverlay()
	if self.overlay then
		self.overlay.window:SetHidden(true)
	end
end

A.MARK("Watch")
