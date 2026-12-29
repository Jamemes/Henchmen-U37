-- Regression harness for the Update 37.1 CriminalsManager lookup API.
local post_hooks = {}
Hooks = {
    PostHook = function(_, class, method, id, callback)
        post_hooks[id] = callback
    end
}

BlackMarketManager = {
    _get_concealment = function() return 0 end
}
CriminalsManager = {
    get_free_character_name = function() return nil end,
    _remove = function() end,
    add_character = function() end,
    set_unit = function() end
}

function alive(unit)
    return unit ~= nil and unit._alive ~= false
end

function deep_clone(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, item in pairs(value) do
        result[deep_clone(key)] = deep_clone(item)
    end
    return result
end

local inventory = {
    _mask_unit_name = "mask_default_unit",
    _mask_visibility = true,
    refresh_count = 0,
    set_mask_visibility = function(self, visible) self._mask_visibility = visible end,
    _unload_mask = function(self) self.refresh_count = self.refresh_count + 1 end,
    preload_mask = function(self) self.refresh_count = self.refresh_count + 1 end
}
local unit = {
    _alive = true,
    inventory = function() return inventory end
}
local character_data = {
    mask_id = nil,
    mask_obj = "mask_default_unit",
    mask_blueprint = nil,
    ai = true
}
local static_data = {ai_mask_id = "mask_default"}

managers = {
    criminals = {
        -- Intentionally no character_by_name(): that method does not exist in U37.1.
        character_static_data_by_name = function(_, name)
            if name == "dallas" then return static_data end
        end,
        character_data_by_name = function(_, name)
            if name == "dallas" then return character_data end
        end,
        character_unit_by_name = function(_, name)
            if name == "dallas" then return unit end
        end
    },
    blackmarket = {
        mask_unit_name_by_mask_id = function(_, mask_id)
            return "mask_unit_for_" .. mask_id
        end
    }
}

tweak_data = {
    blackmarket = {
        masks = {
            mask_default = {unit = "mask_default_unit"},
            mask_custom = {unit = "mask_custom_unit"}
        }
    }
}

dofile("hooks/blackmarketmanager.lua")

local custom_blueprint = {
    color = {id = "red"},
    pattern = {id = "skull"},
    material = {id = "carbon"}
}
HenchmenU37.apply_character_appearance("dallas", {
    mask = "mask_custom",
    mask_blueprint = custom_blueprint
})
assert(character_data.mask_id == "mask_custom", "custom mask ID should be applied")
assert(character_data.mask_obj == "mask_custom_unit", "custom mask unit should be applied")
assert(character_data.mask_blueprint.color.id == "red", "mask blueprint should be copied")
assert(inventory.refresh_count == 2, "already loaded mask should be refreshed")
assert(inventory._mask_visibility == true, "mask visibility should be restored")
assert(character_data.mask_blueprint ~= custom_blueprint, "loadout blueprint must not be aliased")

-- Clearing a custom mask restores the character's native AI mask from static data.
HenchmenU37.apply_character_appearance("dallas", {mask = "character_locked"})
assert(character_data.mask_id == nil, "default mask should clear the crafted mask ID")
assert(character_data.mask_obj == "mask_default_unit", "default AI mask should be restored")
assert(character_data.mask_blueprint == nil, "default mask should clear the crafted blueprint")

-- Unknown/unreserved characters must safely no-op.
local previous_mask = character_data.mask_obj
HenchmenU37.apply_character_appearance("unknown", {mask = "mask_custom"})
assert(character_data.mask_obj == previous_mask, "unknown characters must not mutate data")

-- Exercise the respawn post-hook against the actual U37.1 data lookup contract.
dofile("hooks/criminalsmanager.lua")
local prepared = 0
local armor_applied = 0
HenchmenU37.prepare_character_loadout = function(name)
    assert(name == "dallas")
    prepared = prepared + 1
    return {armor_variant = "level_2"}
end
HenchmenU37.apply_armor_variant = function(target_unit, armor_variant)
    assert(target_unit == unit)
    assert(armor_variant == "level_2")
    armor_applied = armor_applied + 1
end
Network = {is_server = function() return true end}
post_hooks.HenchmenU37_ApplyProfileOnRespawn(managers.criminals, "dallas", unit)
assert(prepared == 1, "respawn should prepare the bot profile")
assert(armor_applied == 1, "respawn should reapply armor variant")

print("character-appearance harness: PASS")
