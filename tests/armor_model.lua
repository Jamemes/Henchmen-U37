-- Isolated harness for the Update 37.1 armor model payload and sequence guard.
Hooks = { PostHook = function() end }
BlackMarketManager = { _get_concealment = function() end }
CriminalsManager = {}
function alive(u) return u ~= nil and u._alive ~= false end
function deep_clone(v) return v end
string.split = function(value, sep, preserve_empty)
    local out, start = {}, 1
    while true do
        local at = string.find(value, sep, start, true)
        if not at then
            local tail = string.sub(value, start)
            if tail ~= '' or preserve_empty then out[#out + 1] = tail end
            break
        end
        local part = string.sub(value, start, at - 1)
        if part ~= '' or preserve_empty then out[#out + 1] = part end
        start = at + #sep
    end
    return out
end
tweak_data = {
    weapon = {factory = {}},
    blackmarket = {masks = {mask_test = {unit = 'units/test_mask'}}, armors = {
        level_1 = {sequence = 'var_model_01'},
        level_7 = {sequence = 'var_model_07'}
    }}
}
managers = {weapon_factory = {}, blackmarket = {}}
dofile('hooks/blackmarketmanager.lua')

local source = {
    primary = '', secondary = '', ability = '', skill = '', mask = 'mask_test',
    mask_blueprint = {
        color = {id = 'color_x'}, pattern = {id = 'pattern_x'}, material = {id = 'material_x'}
    }, armor_variant = 'level_7',
    primary_texture_switches = {optic_part = '2 3', ['part;with=reserved'] = '4 5'},
    secondary_texture_switches = {stock_part = '1 2'}
}
local payload = HenchmenU37.serialize_loadout(3, source)
assert(string.find(payload, '^HU37|5|3|', 1) ~= nil, 'must emit v5')
local parsed = HenchmenU37.deserialize_loadout(payload)
assert(parsed and parsed.profile_index == 3, 'profile index round trip')
assert(parsed.armor_variant == 'level_7', 'armor variant round trip')
assert(parsed.mask == 'mask_test', 'mask round trip')
assert(parsed.mask_blueprint.color.id == 'color_x', 'mask color round trip')
assert(parsed.mask_blueprint.pattern.id == 'pattern_x', 'mask pattern round trip')
assert(parsed.mask_blueprint.material.id == 'material_x', 'mask material round trip')
assert(parsed.primary_texture_switches.optic_part == '2 3', 'primary texture switch round trip')
assert(parsed.primary_texture_switches['part;with=reserved'] == '4 5', 'texture switch escaping')
assert(parsed.secondary_texture_switches.stock_part == '1 2', 'secondary texture switch round trip')

-- A v4 packet remains readable and receives empty texture-switch snapshots.
local v4 = table.concat({'HU37','4','2','','','','','','','','','mask_test','c','p','m','level_7'}, '|')
local parsed_v4 = HenchmenU37.deserialize_loadout(v4)
assert(parsed_v4 and parsed_v4.profile_index == 2, 'v4 compatibility')
assert(parsed_v4.armor_variant == 'level_7', 'v4 armor compatibility')
assert(next(parsed_v4.primary_texture_switches) == nil, 'v4 empty primary textures')

-- A v3 packet remains readable and receives the level_1 default.
local v3 = table.concat({'HU37','3','2','','','','','','','','','mask_test','c','p','m'}, '|')
local parsed_v3 = HenchmenU37.deserialize_loadout(v3)
assert(parsed_v3 and parsed_v3.profile_index == 2, 'v3 compatibility')
assert(parsed_v3.armor_variant == 'level_1', 'v3 armor default')

local sequence_calls = 0
local unit = {
    _alive = true,
    key = function() return 7001 end,
    damage = function()
        return {
            has_sequence = function(_, sequence) return sequence == 'var_model_07' end,
            run_sequence_simple = function(_, sequence)
                assert(sequence == 'var_model_07')
                sequence_calls = sequence_calls + 1
            end
        }
    end
}
assert(HenchmenU37.apply_armor_variant(unit, 'level_7') == true, 'supported model should apply')
assert(sequence_calls == 1, 'sequence invoked exactly once')
assert(HenchmenU37.apply_armor_variant(unit, 'level_7') == true, 'same variant should be treated as already applied')
assert(sequence_calls == 1, 'same variant must not re-run the sequence')
assert(HenchmenU37.apply_armor_variant(unit, 'level_1') == false, 'unsupported model should be skipped')
assert(sequence_calls == 1, 'unsupported model must not invoke sequence')
assert(HenchmenU37.apply_armor_variant({_alive=false}, 'level_7') == false, 'dead unit guard')
HenchmenU37.clear_armor_variant_cache(unit)
assert(HenchmenU37._armor_variant_by_unit_key[7001] == nil, 'unit cache cleanup')
print('armor-model harness: PASS')
