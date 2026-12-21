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

local lib = LibLFCrafting
local instances = {}

local function Message(self)
    local text = self.owner .. " couldn't check item protection with the third-party addon FCOItemSaver. "
        .. "Items it couldn't check are treated as protected. This can prevent crafting or hide items.\n\n"
        .. "If you ignore FCOItemSaver, " .. self.owner .. " may use or destroy items you marked as protected "
        .. "until you reload the UI or re-enable protection. ESO's own item locks still apply."

    if self.automates then return text .. " Automatic daily crafting will pause in this addon." end

    return text
end

-- Only an explicit false makes a checked stack available to the station.
local function Locked(self, key, fallback, bag, slot)
    if self.disabled or not FCOIS then return false end

    if fallback and type(FCOIS) == "table" and not FCOIS[key] and type(FCOIS[fallback]) == "function" then
        key = fallback
    end

    return self:Call(key, bag, slot) ~= false
end

local function Alchemy(self, bag, slot)
    return Locked(self, "IsAlchemyDestroyLocked", nil, bag, slot)
end

local function Creation(self, bag, slot)
    return Locked(self, "IsEnchantingCreationLocked", "IsEnchantingLocked", bag, slot)
end

local function Extraction(self, bag, slot)
    return Locked(self, "IsEnchantingExtractionLocked", "IsEnchantingLocked", bag, slot)
end

-- Gear operations have separate jewellery checks in newer FCOIS versions.
local function Gear(self, kind, jewellery, bag, slot)
    local key = "Is" .. kind .. "Locked"

    if jewellery then return Locked(self, "IsJewelry" .. kind .. "Locked", key, bag, slot) end

    return Locked(self, key, nil, bag, slot)
end

-- Each station shares its protection state with its embedded panels.
function lib.FCOIS(owner)
    owner = owner or "LibLFCrafting"

    if not instances[owner] then
        instances[owner] = lib.Integration(owner, "FCOItemSaver", {
            api = "FCOIS", message = Message, missing = "Missing protection function",
            validate = function(value)
                if type(value) ~= "boolean" then return "Expected a boolean, got " .. type(value) end
            end,
            Alchemy = Alchemy, Creation = Creation, Extraction = Extraction, Gear = Gear,
        })
    end

    return instances[owner]
end
