-- Isolated harness for independent per-profile weapon part editing.
Hooks = {PostHook = function() end}
BlackMarketManager = {_get_concealment = function() end}
CriminalsManager = {}
function alive(unit) return unit ~= nil and unit._alive ~= false end
function deep_clone(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, item in pairs(value) do result[deep_clone(key)] = deep_clone(item) end
    return result
end
function table.contains(values, value)
    for _, item in ipairs(values or {}) do
        if item == value then return true end
    end
    return false
end
string.split = function(value, sep, preserve_empty)
    local out, start = {}, 1
    while true do
        local at = string.find(value, sep, start, true)
        if not at then
            local tail = string.sub(value, start)
            if tail ~= "" or preserve_empty then out[#out + 1] = tail end
            break
        end
        local part = string.sub(value, start, at - 1)
        if part ~= "" or preserve_empty then out[#out + 1] = part end
        start = at + #sep
    end
    return out
end

local initial_blueprint = {"barrel_standard", "stock_wood", "gadget_suppressor"}
local function clone_array(array)
    local result = {}
    for i, value in ipairs(array) do result[i] = value end
    return result
end

local owned_dlc = {}
managers = {
    dlc = {
        has_dlc = function(_, dlc) return owned_dlc[dlc] == true end
    },
    weapon_factory = {
        unpack_blueprint_from_string = function(_, _, value)
            if value == "" then return {} end
            return string.split(value, ",", false)
        end,
        get_default_blueprint_by_factory_id = function() return clone_array(initial_blueprint) end,
        get_parts_from_factory_id = function()
            return {
                barrel = {"barrel_standard", "barrel_compact", "barrel_locked", "barrel_dlc_drop", "barrel_dlc_free"},
                stock = {"stock_wood", "stock_heavy"},
                gadget = {"gadget_suppressor"}
            }
        end,
        _get_forbidden_parts = function(_, _, blueprint)
            local forbidden = {}
            if table.contains(blueprint, "barrel_compact") then
                forbidden.stock_wood = "barrel_compact"
            end
            return forbidden
        end,
        get_assembled_blueprint = function(_, _, blueprint) return clone_array(blueprint) end,
        blueprint_to_string = function(_, _, blueprint) return table.concat(blueprint, ",") end
    },
    blackmarket = {}
}

tweak_data = {
    weapon = {
        factory = {
            parts = {
                barrel_standard = {type = "barrel"},
                barrel_compact = {type = "barrel"},
                barrel_locked = {type = "barrel"},
                barrel_dlc_drop = {type = "barrel"},
                barrel_dlc_free = {type = "barrel"},
                stock_wood = {type = "stock"},
                stock_heavy = {type = "stock"},
                gadget_suppressor = {type = "gadget"},
                not_allowed = {type = "barrel"}
            },
            hu37_test_npc = {optional_types = {"gadget"}}
        }
    },
    blackmarket = {
        masks = {},
        armors = {},
        weapon_mods = {
            barrel_locked = {pc = 20},
            barrel_dlc_drop = {pc = 40, dlc = "test_pack"},
            barrel_dlc_free = {dlc = "free_pack"}
        }
    },
    dlc = {free_pack = {free = true}}
}

dofile("hooks/blackmarketmanager.lua")

local loadout = {
    primary = "hu37_test_npc",
    primary_blueprint_string = "barrel_standard,stock_wood,gadget_suppressor",
    primary_texture_switches = {stock_wood = "wood", gadget_suppressor = "2 3"}
}
local owned_parts = {}
local manager = setmetatable({}, {__index = BlackMarketManager})
function manager:has_inventory_item(global_value, category, part_id)
    assert(global_value == "normal", "default inventory lookup should use the normal global value fallback")
    assert(category == "weapon_mods", "weapon mods must use the weapon_mods inventory category")
    assert(type(part_id) == "string", "part ID must be passed as the third argument")
    return owned_parts[part_id] == true
end
function manager:henchman_loadout(index)
    assert(index == 1)
    return loadout
end

local ok, reason = manager:set_henchman_weapon_part(1, "primaries", "barrel", "barrel_compact")
assert(ok, "valid compatible part should be accepted: " .. tostring(reason))
local factory_id, blueprint = manager:henchman_weapon_mod_data(1, "primaries")
assert(factory_id == "hu37_test_npc")
assert(table.contains(blueprint, "barrel_compact"), "replacement barrel should be saved")
assert(not table.contains(blueprint, "barrel_standard"), "old barrel should be replaced")
assert(not table.contains(blueprint, "stock_wood"), "part forbidden by replacement should be removed")
assert(loadout.primary_texture_switches.stock_wood == nil, "texture switch for a removed part should be cleared")

local unchanged = loadout.primary_blueprint_string
local bad_ok, bad_reason = manager:set_henchman_weapon_part(1, "primaries", "barrel", "not_allowed")
assert(not bad_ok and bad_reason == "part_not_allowed", "parts outside factory allow-list must be rejected")
assert(loadout.primary_blueprint_string == unchanged, "rejected part must not mutate the saved blueprint")

local locked_ok, locked_reason = manager:set_henchman_weapon_part(1, "primaries", "barrel", "barrel_locked")
assert(not locked_ok and locked_reason == "part_not_unlocked", "unowned unlockable part must be rejected")
owned_parts.barrel_locked = true
local owned_ok, owned_reason = manager:set_henchman_weapon_part(1, "primaries", "barrel", "barrel_locked")
assert(owned_ok, "inventory-owned attachment should be accepted: " .. tostring(owned_reason))

local dlc_without_item = manager:set_henchman_weapon_part(1, "primaries", "barrel", "barrel_dlc_drop")
assert(not dlc_without_item, "owning a DLC must not unlock a drop-only attachment without its inventory item")
owned_dlc.test_pack = true
local dlc_still_without_item = manager:set_henchman_weapon_part(1, "primaries", "barrel", "barrel_dlc_drop")
assert(not dlc_still_without_item, "DLC ownership alone must not replace inventory ownership")
owned_parts.barrel_dlc_drop = true
local dlc_and_item = manager:set_henchman_weapon_part(1, "primaries", "barrel", "barrel_dlc_drop")
assert(dlc_and_item, "DLC drop attachment should be accepted when both DLC and item are owned")
local free_dlc = manager:set_henchman_weapon_part(1, "primaries", "barrel", "barrel_dlc_free")
assert(free_dlc, "a genuinely free DLC part should be accepted without an inventory drop")

local remove_ok = manager:set_henchman_weapon_part(1, "primaries", "gadget", nil)
assert(remove_ok, "optional part should be removable")
local _, without_gadget = manager:henchman_weapon_mod_data(1, "primaries")
assert(not table.contains(without_gadget, "gadget_suppressor"), "optional part should be absent")
assert(loadout.primary_texture_switches.gadget_suppressor == nil, "texture switch for a removed optional part should be cleared")

local required_ok, required_reason = manager:set_henchman_weapon_part(1, "primaries", "stock", nil)
assert(not required_ok and required_reason == "part_type_required", "required part type must not be removed")
print("weapon-parts harness: PASS")
