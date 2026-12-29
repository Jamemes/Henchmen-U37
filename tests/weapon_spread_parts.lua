-- Integration harness for per-part spread_multi collection in the NPC weapon hook.
function Vector3()
    return {}
end

function alive(unit)
    return unit ~= nil and unit._alive ~= false
end

HenchmenU37 = {
    calculate_weapon_spread_axes = function(weapon_tweak, spread_stat, is_moving, spread_multi)
        local pose = is_moving and "moving_standing" or "standing"
        local values = weapon_tweak.spread[pose] or weapon_tweak.spread.standing
        local x = type(values) == "table" and values[1] or values
        local y = type(values) == "table" and values[2] or values
        x, y = x * spread_stat, y * spread_stat
        if spread_multi then
            x = x * (spread_multi[1] or 0)
            y = y * (spread_multi[2] or 0)
        end
        return x, y
    end
}

local part_stats = {
    optic = {stats = {spread = -1, spread_multi = {0.8, 0.5}}},
    stock = {stats = {spread = 0, spread_multi = {0.45, 0.75}}},
    forbidden_grip = {stats = {spread = 4, spread_multi = {8, 8}}}
}

local part_data_lookups = 0
managers = {
    weapon_factory = {
        _get_forbidden_parts = function(_, factory_id, blueprint)
            return {forbidden_grip = true}
        end,
        _part_data = function(_, part_id, factory_id)
            part_data_lookups = part_data_lookups + 1
            return part_stats[part_id]
        end
    }
}

tweak_data = {
    weapon = {
        stats = {spread = {2, 1.8, 1.6, 1.4, 1.2, 1, 0.8, 0.6, 0.4, 0.2}},
        hu37_test_weapon = {
            stats = {spread = 7},
            spread = {
                standing = {2, 4},
                moving_standing = {3, 5}
            }
        }
    }
}

RaycastWeaponBase = {
    fire = function() end
}
NewNPCRaycastWeaponBase = {
    trigger_held = function() end,
    _get_spread = function() return 99, 99 end,
    fire = function() end,
    _fire_raycast = function() end
}

dofile("hooks/newnpcraycastweaponbase.lua")

local movement = {_moving = true}
local user_unit = {
    _alive = true,
    movement = function() return movement end
}
local weapon = {
    _hu37_use_player_stats = true,
    _name_id = "hu37_test_weapon",
    _spread = 0.2,
    _factory_id = "hu37_test_factory",
    _blueprint = {"optic", "stock", "forbidden_grip"}
}

local spread_x, spread_y = NewNPCRaycastWeaponBase._get_spread(weapon, user_unit)
assert(math.abs(spread_x - 3.75) < 0.000001, "selected base spread stat and part spread index must be used")
assert(math.abs(spread_y - 6.25) < 0.000001, "selected base spread stat and part spread index must affect Y")
assert(part_data_lookups == 2, "forbidden parts must not be read")

-- A repeated shot should reuse the modifier cache for the same assembly.
NewNPCRaycastWeaponBase._get_spread(weapon, user_unit)
assert(part_data_lookups == 2, "spread modifiers should be cached per assembly")

-- Replacing the assembled blueprint invalidates the cache.
weapon._blueprint = {"optic", "forbidden_grip"}
spread_x, spread_y = NewNPCRaycastWeaponBase._get_spread(weapon, user_unit)
assert(math.abs(spread_x - 2.4) < 0.000001, "new blueprint should refresh base spread stat and spread X")
assert(math.abs(spread_y - 2.5) < 0.000001, "new blueprint should refresh base spread stat and spread Y")
assert(part_data_lookups == 3, "new assembly should rebuild spread modifier cache")
print("weapon-spread-parts harness: PASS")
