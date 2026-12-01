-- Noticing a harvest.
--
-- Nothing of the client is hooked. The tick asks GetInteractionType() (one call, ten times a second) and remembers where
-- the player stood when it became INTERACTION_HARVEST; the loot that follows (EVENT_LOOT_RECEIVED) says what it was. The
-- loot can arrive a moment after the interaction has ended, so the harvest is remembered for GRACE_MS.
--
-- The kind comes from the item's type, which is the same in every language. Items that a node gives on the side (style
-- materials, furnishing materials ...) have no kind and are passed over: the next item of the same harvest decides.
local A = PBS_HARVESTMAP

local GRACE_MS = 3000
local SEEN_MS = 3000 -- a prompt gone for this long is a new sighting
local REACH_CM = 500

local function WithinReach(x, y, z, tx, ty, tz)
	return math.abs(ty - y) <= A.FLOOR_CM and (tx - x) ^ 2 + (tz - z) ^ 2 <= REACH_CM ^ 2
end

-- Interactable prompts expose no object XYZ. Estimate the spot from the actual camera
-- (also in third person), intersecting the reticle ray with a low object on the player's floor.
local camera
local aim = {}
local function Available(name)
	return type(_G[name]) == "function" and not (IsPrivateFunction and IsPrivateFunction(name))
		and not (IsProtectedFunction and IsProtectedFunction(name))
end
local canProject = Available("Set3DRenderSpaceToCurrentCamera") and Available("GuiRender3DPositionToWorldPosition")
local function ProjectPrompt(x, y, z, zone, name, now)
	if not camera then
		camera = WINDOW_MANAGER:CreateTopLevelWindow("PBsHarvestMapAim")
		camera:SetHidden(true)
		camera:Create3DRenderSpace()
	end
	Set3DRenderSpaceToCurrentCamera("PBsHarvestMapAim")
	local ox, oy, oz = camera:Get3DRenderSpaceOrigin()
	local cx, cy, cz = GuiRender3DPositionToWorldPosition(ox, oy, oz)
	local rfx, rfy, rfz = camera:Get3DRenderSpaceForward()
	if not (A.IsNumber(ox) and A.IsNumber(oy) and A.IsNumber(oz) and A.IsNumber(cx) and A.IsNumber(cy) and A.IsNumber(cz)
		and A.IsNumber(rfx) and A.IsNumber(rfy) and A.IsNumber(rfz)) then
		return
	end
	local rn = math.sqrt(rfx*rfx + rfy*rfy + rfz*rfz)
	if rn < 0.9 or rn > 1.1 then return end
	-- Convert the forward vector through the client's own 3D-to-world transform so any axis sign or
	-- orientation difference between GuiRender3D space and raw world coordinates cancels automatically.
	local wx, wy, wz = GuiRender3DPositionToWorldPosition(ox + 20*rfx, oy + 20*rfy, oz + 20*rfz)
	if not (A.IsNumber(wx) and A.IsNumber(wy) and A.IsNumber(wz)) then
		return
	end
	local fx, fy, fz = wx - cx, wy - cy, wz - cz
	local norm = math.sqrt(fx*fx + fy*fy + fz*fz)
	if norm < 1 then return end
	fx, fy, fz = fx/norm, fy/norm, fz/norm
	local continuous = aim.name == name and aim.zone == zone and now - aim.at <= 300
	aim.at = now
	if continuous then
		-- Reuse a fix only while this ray still hits the same spot.
		if aim.tx then
			local dx, dy, dz = aim.tx-cx, aim.ty-cy, aim.tz-cz
			local t = dx*fx + dy*fy + dz*fz
			if t > 0 and (dx-t*fx)^2+(dy-t*fy)^2+(dz-t*fz)^2 <= 25^2
				and WithinReach(x, y, z, aim.tx, aim.ty, aim.tz) then
				return aim.tx, aim.tz, aim.ty
			end
			continuous = false
		else
			-- Closest points on two forward rays. A sideways camera movement
			-- supplies depth even when the sight line is almost horizontal.
			local dx, dy, dz = aim.x-cx, aim.y-cy, aim.z-cz
			local baseline = dx*dx + dy*dy + dz*dz
			local b = aim.fx*fx + aim.fy*fy + aim.fz*fz
			local den = 1-b*b
			if baseline > 25^2 and baseline < REACH_CM^2 and den > 0.003 then
				local d, e = aim.fx*dx + aim.fy*dy + aim.fz*dz, fx*dx + fy*dy + fz*dz
				local t0, t1 = (b*e-d)/den, (e-b*d)/den
				local ax, ay, az = aim.x+t0*aim.fx, aim.y+t0*aim.fy, aim.z+t0*aim.fz
				local bx, by, bz = cx+t1*fx, cy+t1*fy, cz+t1*fz
				local tx, ty, tz = (ax+bx)/2, (ay+by)/2, (az+bz)/2
				local gap2 = (ax-bx)^2+(ay-by)^2+(az-bz)^2
				-- At close range a short sidestep supplies depth. Bound how
				-- much rounding and a small change of aim can amplify along
				-- these rays before accepting a short or shallow baseline.
				local wellSeparated = baseline > 50^2 and den > 0.015
				local rayError = 1.5 + 0.002*math.max(t0, t1) + math.sqrt(gap2)
				if t0 > 0 and t1 > 0 and (wellSeparated or rayError^2 <= 25^2*den)
					and gap2 <= 15^2 and gap2 <= 45^2 * den
					and WithinReach(x, y, z, tx, ty, tz) then
					aim.tx, aim.ty, aim.tz = tx, ty, tz
					return tx, tz, ty
				end
				if wellSeparated or gap2 > 15^2 then continuous = false end
			elseif baseline >= REACH_CM^2 then
				continuous = false
			end
		end
	end
	if not continuous then
		aim.name, aim.zone, aim.tx = name, zone, nil
		aim.x, aim.y, aim.z, aim.fx, aim.fy, aim.fz = cx, cy, cz, fx, fy, fz
	end
	if fy > -0.25 then return end
	local along = (y + 35 - cy) / fy
	local tx, tz = cx + along * fx, cz + along * fz
	local h2 = (tx - x) ^ 2 + (tz - z) ^ 2
	local maxReach = fy > -0.35 and 350 or REACH_CM
	if along > 0 and h2 <= maxReach ^ 2 then
		local aimErr = 40 * math.sqrt(math.max(0, 1 - fy*fy)) / (-fy)
		return tx, tz, nil, aimErr
	end
end

local function PromptPosition(x, y, z, zone, name, now)
	if canProject then
		local ok, tx, tz, ty, aimErr = pcall(ProjectPrompt, x, y, z, zone, name, now)
		if ok and tx then
			return tx, tz, true, ty, aimErr
		end
	end
	return x, z, false
end

local KINDS -- item type -> kind; built on first use
local function Kinds()
	if not KINDS then
		KINDS = {}
		local function put(itemType, kind)
			if itemType ~= nil then
				KINDS[itemType] = kind
			end
		end
		put(ITEMTYPE_BLACKSMITHING_RAW_MATERIAL, A.ORE)
		put(ITEMTYPE_JEWELRYCRAFTING_RAW_MATERIAL, A.ORE) -- dust seams stand where the ore does
		put(ITEMTYPE_CLOTHIER_RAW_MATERIAL, A.FIBRE)
		put(ITEMTYPE_WOODWORKING_RAW_MATERIAL, A.WOOD)
		put(ITEMTYPE_ENCHANTING_RUNE_POTENCY, A.RUNE)
		put(ITEMTYPE_ENCHANTING_RUNE_ESSENCE, A.RUNE)
		put(ITEMTYPE_ENCHANTING_RUNE_ASPECT, A.RUNE)
		put(ITEMTYPE_POTION_BASE, A.WATER)
	end
	return KINDS
end

-- Reagents by item: the plants only. What comes from animals (butterflies, torchbugs ...) has no fixed place.
local REAGENTS = { [77590] = A.FLOWER, [150672] = A.CRIMSON, [30165] = A.WATERPLANT, [30166] = A.WATERPLANT }
for id = 30148, 30156 do
	REAGENTS[id] = A.MUSHROOM
end
for id = 30157, 30164 do
	REAGENTS[id] = A.FLOWER
end

-- The kind, or nil when this is not something a node is known by.
function A.KindOf(link)
	local itemType = GetItemLinkItemType(link)
	if itemType == ITEMTYPE_REAGENT then
		return REAGENTS[GetItemLinkItemId(link) or 0]
	end
	return Kinds()[itemType]
end

A.harvest = { on = false, fishing = false, done = true, seenAt = -GRACE_MS, zone = 0, x = 0, y = 0, z = 0 }

function A:SampleInteraction(now)
	local h = self.harvest
	local interaction = GetInteractionType()
	if interaction == INTERACTION_FISH then
		if not h.fishing then
			h.fishing = true
			local zone, x, y, z = A.PlayerWorld()
			if zone and self.sv.enabled then
				self:EnsureZone(zone)
				self:AddNode(A.FISHING, x, y, z)
			end
		end
	else
		h.fishing = false
	end
	if interaction == INTERACTION_HARVEST then
		if not h.on then
			h.on = true
			self.seen.harvest = self.seen.harvest + 1
			local zone, x, y, z = A.PlayerWorld()
			-- what is known by its name (a herbalist's satchel, a clam) is already recorded: its loot decides nothing
			local p = self.prompt
			local sameTarget = zone and p.zone == zone and WithinReach(x, y, z, p.x, p.y, p.z)
			h.done = not zone or (sameTarget and now - p.namedAt <= SEEN_MS and
				(p.kind or p.namedKind == A.HERBALIST or p.namedKind == A.CLAM or p.namedKind == A.RUNE))
			if not h.done then
				p.namedAt = -1e9
			end
			h.zone, h.x, h.y, h.z = zone or 0, x or 0, y or 0, z or 0
			h.aimX, h.aimZ = nil, nil
			h.aimY = nil
			if sameTarget and p.aimed and now - p.harvestAt <= SEEN_MS then
				h.aimX, h.aimZ = p.x, p.z
				h.aimY = p.fixed and p.y or nil
			end
		end
		h.seenAt = now
	else
		h.on = false
	end
end

function A:OnLoot(link, lootType, isSelf, now)
	if not self.sv.enabled or not isSelf or lootType ~= LOOT_TYPE_ITEM or type(link) ~= "string" then
		return
	end
	self.seen.loot = self.seen.loot + 1
	if not self.harvest.on and GetInteractionType() == INTERACTION_HARVEST and A.OnHud() then
		self:SamplePrompt(now)
	end
	self:SampleInteraction(now) -- the tick may not have come round yet
	local h = self.harvest
	if h.done or now - h.seenAt > GRACE_MS then
		self:LootedNamed(now)
		return
	end
	self.seen.lootOfHarvest = self.seen.lootOfHarvest + 1
	local kind = A.KindOf(link)
	if not kind then
		self.diag.ignored = link
		return
	end
	h.done = true
	self:EnsureZone(h.zone)
	local qx, qz, solved, qy = self:LiveHarvest(kind, h.aimX or h.x, h.y, h.aimZ or h.z, now, h.x, h.z)
	if h.aimY then
		self:AddNode(kind, h.aimX, h.aimY, h.aimZ, now, true)
	else
		self:AddNode(kind, qx or h.aimX or h.x, qy or h.y, qz or h.aimZ or h.z, now, solved)
	end
end

-- ---------------------------------------------------------------------------------------
-- Things that are not harvested: chests, safeboxes, and what is known by its name
--
-- The reticle's own answer, GetGameCameraInteractableActionInfo(), is read with the tick (the client reads it every frame). It
-- is there only while the thing is within reach. Keep the position sampled with the prompt for the later event.
--   * A recognised CHEST can be recorded on its unowned, non-criminal Unlock prompt. Other names use EVENT_BEGIN_LOCKPICK
--     with that same prompt; a SAFEBOX needs an owned "Steal From" lock. A locked door ("Unlock", owned) is neither.
--     They count as taken when the lock opens.
--   * Heavy sacks, Thieves Troves, stashes, clams, satchels and psijic portals are known by their names (the game has no
--     other mark for them), as soon as the prompt is seen. They count as taken when something is looted right after, or
--     when the prompt says they are empty.
--   * A FISHING place is where the player starts to fish (SampleInteraction).
-- ---------------------------------------------------------------------------------------

local LOOT_MS = 5000
local PICK_MS = 120000 -- a lock that opens later than this is another one

-- As the game writes them in each language, in lower-case ASCII (other letters as they are). The Japanese name of the
-- herbalist's satchel is not known here; what it gives is then recorded as the plant it is.
local NAMES = {}
local function put(kind, ...)
	for i = 1, select("#", ...) do
		NAMES[(select(i, ...))] = kind
	end
end
put(A.SACK, "heavy sack", "heavy crate", "重い袋", "重い木枠箱", "schwerer sack", "schwere kiste", "sac lourd", "caisse pesante",
	"saco pesado", "caja pesada", "Тяжелый мешок", "тяжелый мешок", "Тяжелый ящик", "тяжелый ящик")
put(A.TROVE, "thieves trove", "盗賊の宝", "diebesgut", "trésor des voleurs", "tesoro de los ladrones", "Воровской тайник", "воровской тайник")
put(A.STASH, "loose panel", "loose tile", "loose stone", "はがれたパネル", "はがれたタイル", "ルースストーン", "lose tafel", "lose platte",
	"loser stein", "panneau mobile", "tuile descellée", "pierre délogée", "panel suelto", "baldosa suelta", "piedra suelta",
	"Податливая панель", "податливая панель", "Податливая плита", "податливая плита", "Расшатанный камень", "расшатанный камень")
put(A.CLAM, "giant clam", "ジャイアントクラム", "riesenmuschel", "palourde géante", "almeja gigante", "Гигантский моллюск", "гигантский моллюск")
put(A.HERBALIST, "herbalist's satchel", "ranzen des kräuterkenners", "besace d'herboriste", "bolsa de herborista", "Сумка травника", "сумка травника")
put(A.RUNE, "psijic portal", "サイジックのポータル", "psijik-portal", "portail psijique", "portal psijic", "Портал Псиджиков", "портал псиджиков")

local function LowerAscii(letter)
	return string.char(letter:byte() + 32)
end

-- Byte-wise on purpose: string.lower and the character classes cut Japanese text apart under some locales.
function A.LowerName(name)
	return (name:gsub("[A-Z]", LowerAscii))
end

function A.KindOfName(name)
	local mark = name:find("^", 1, true) -- "Diebesgut^n"
	if mark then
		name = name:sub(1, mark - 1)
	end
	return NAMES[A.LowerName(name)]
end

local chestNames = { ["宝箱"] = true, ["chest"] = true, ["treasure chest"] = true, ["schatztruhe"] = true,
	["coffre au trésor"] = true, ["cofre del tesoro"] = true }

-- name, kind: what is in the reticle now. namedKind, namedAt, zone, x, y, z: the last thing known by its name.
A.prompt = { name = nil, kind = nil, namedKind = nil, namedAt = -1e9, harvestAt = -1e9, emptyNoted = false, zone = 0, x = 0, y = 0, z = 0,
	lockKind = nil, lockAt = -1e9, pickKind = nil, pickAt = -1e9, pickZone = 0, pickX = 0, pickY = 0, pickZ = 0 }

function A:ResetInteraction()
	local p = self.prompt
	aim.name = nil
	p.namedAt, p.harvestAt, p.lockAt, p.pickAt = -1e9, -1e9, -1e9, -1e9
	self.harvest.on, self.harvest.done, self.harvest.fishing = false, true, false
end

function A:SamplePrompt(now, lockCamera)
	local p = self.prompt
	local action, name, _, isOwned, info, _, _, isCriminal = GetGameCameraInteractableActionInfo()
	if name ~= p.name then
		aim.name = nil
		p.name = name
		p.kind = type(name) == "string" and A.KindOfName(name) or nil
		p.isChest = type(name) == "string" and chestNames[A.LowerName(name:match("^[^%^]*"))]
	end
	if not name or name == "" then
		return -- the prompt normally disappears before the interaction event
	end
	local kind, lockKind = p.kind, nil
	if info == ADDITIONAL_INTERACT_INFO_LOCKED and action ~= nil and action == GetString(SI_GAMECAMERAACTIONTYPE12) and not isOwned
		and not isCriminal then
		lockKind = A.CHEST
	elseif info == ADDITIONAL_INTERACT_INFO_LOCKED and action ~= nil and action == GetString(SI_GAMECAMERAACTIONTYPE20) and isOwned then
		lockKind = A.SAFEBOX
	end
	local harvest = not kind and action and action == GetString(SI_GAMECAMERAACTIONTYPE3)
	if lockKind == A.CHEST and p.isChest then kind = A.CHEST end
	local namedAt = p.namedAt
	p.lockAt, p.namedAt, p.harvestAt = -1e9, -1e9, -1e9
	if not (kind or lockKind or harvest) then
		aim.name = nil
		return
	end
	local zone, x, y, z = A.PlayerWorld()
	if not zone then
		return
	end
	local tx, tz, aimed, hitY, aimErr = x, z, false
	if not lockCamera then tx, tz, aimed, hitY, aimErr = PromptPosition(x, y, z, zone, name, now) end
	if lockKind then p.lockKind, p.lockAt = lockKind, now end
	if kind then
		local same = p.namedKind == kind and p.zone == zone and now - namedAt <= SEEN_MS
			and WithinReach(tx, y, tz, p.x, p.y, p.z)
		if same and hitY and p.fixed and (tx-p.x)^2 + (tz-p.z)^2 > 125^2 then same = false end
		local betterAim = aimed and not p.fixed and (not p.aimed or (aimErr and p.aimErr and aimErr < p.aimErr - 15))
		if not same or betterAim or (hitY and not p.fixed) then
			self:EnsureZone(zone)
			local moved = false
			if same and betterAim and not hitY then
				local existing = self:NodeAt(kind, p.x, p.y, p.z)
				if existing and not self.zone.fixed[existing] then
					self:MoveNode(existing, tx, y, tz)
					self:DataChanged()
					moved = true
				end
			end
			if not moved then
				self:AddNode(kind, tx, hitY or y, tz, nil, hitY ~= nil)
			end
			p.x, p.y, p.z, p.aimed, p.fixed, p.aimErr = tx, hitY or y, tz, aimed, hitY ~= nil, aimErr
			if not same then
				p.emptyNoted = false
			end
		end
		p.namedKind, p.namedAt = kind, now
		if info == ADDITIONAL_INTERACT_INFO_EMPTY and not p.emptyNoted then
			p.emptyNoted = true
			self:MarkTaken(kind, p.x, p.y, p.z, now)
		end
	else
		p.x, p.y, p.z, p.aimed, p.fixed, p.aimErr = tx, hitY or y, tz, aimed, hitY ~= nil, aimErr
		if not lockKind then
			p.harvestAt = now
		end
	end
	p.zone = zone
end

function A:OnBeginLockpick(now)
	local p = self.prompt
	if not self.sv.enabled then
		return
	end
	local ok, lockCamera = false, false
	if Available("IsInteractionUsingInteractCamera") then ok, lockCamera = pcall(IsInteractionUsingInteractCamera) end
	lockCamera = ok and lockCamera
	-- Once the camera has cut to the lock it no longer supplies a second
	-- view through the player's reticle. Keep the last pre-interaction sight.
	local hasNewPrompt = false
	if lockCamera then
		local _, currentName = GetGameCameraInteractableActionInfo()
		hasNewPrompt = currentName and currentName ~= "" and currentName ~= p.name
	end
	if not lockCamera or hasNewPrompt or now - p.lockAt > SEEN_MS then self:SamplePrompt(now, lockCamera) end
	local zone, x, y, z = A.PlayerWorld()
	if not zone or zone ~= p.zone or now - p.lockAt > SEEN_MS or not WithinReach(x, y, z, p.x, p.y, p.z) then
		return
	end
	self:EnsureZone(zone)
	local usedLockCamera = false
	if lockCamera and not p.fixed and (not p.aimed or (p.aimErr or 0) > 100) then
		local cx, cy, cz = A.CameraWorld(x, y, z)
		if cx and WithinReach(x, y, z, cx, cy, cz) then
			local i = self:FindNode(p.lockKind, cx, cy, cz, true)
			if i and not self.zone.fixed[i] then
				self:MoveNode(i, cx, cy, cz)
				self:DataChanged()
			elseif not i then
				-- The lock camera is a better estimate than the player's feet,
				-- but must not merge with a different, measured lock nearby.
				i = self:AddNode(p.lockKind, cx, cy, cz, nil, false, true)
			end
			if i then
				p.x, p.y, p.z = self.zone.x[i], self.zone.y[i], self.zone.z[i]
				usedLockCamera = true
			end
		end
	end
	if not usedLockCamera and (p.namedKind ~= A.CHEST or now - p.namedAt > SEEN_MS) then
		self:AddNode(p.lockKind, p.x, p.y, p.z, nil, p.fixed)
	end
	p.pickKind, p.pickAt, p.pickZone, p.pickX, p.pickY, p.pickZ = p.lockKind, now, zone, p.x, p.y, p.z
	p.lockAt = -1e9
end

function A:OnLockOpened(now)
	local p = self.prompt
	if now - p.pickAt <= PICK_MS and p.pickZone == self.zone.id then
		self:MarkTaken(p.pickKind, p.pickX, p.pickY, p.pickZ, now)
	end
	p.pickAt = -1e9
end

-- Something was looted right after the prompt of a thing known by its name was up.
function A:LootedNamed(now)
	local p = self.prompt
	if p.namedKind ~= A.CHEST and now - p.namedAt <= LOOT_MS and p.zone == self.zone.id then
		local zone, x, y, z = A.PlayerWorld()
		if zone == p.zone and WithinReach(x, y, z, p.x, p.y, p.z) then
			self:MarkTaken(p.namedKind, p.x, p.y, p.z, now)
		end
	end
end

A.loaded.Detect = true
