-- Pure helper harness for the crafted Team AI weapon spread calculation.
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
tweak_data = {weapon = {factory = {}}, blackmarket = {masks = {}, armors = {}}}
managers = {weapon_factory = {}, blackmarket = {}}
dofile('hooks/blackmarketmanager.lua')

local standing_x, standing_y = HenchmenU37.calculate_weapon_spread_axes({
    spread = {standing = 1.5, moving_standing = 2.5}
}, 0.4, false)
assert(math.abs(standing_x - 0.6) < 0.000001, 'standing X spread')
assert(math.abs(standing_y - 0.6) < 0.000001, 'standing Y spread')

local moving_x, moving_y = HenchmenU37.calculate_weapon_spread_axes({
    spread = {standing = 1, moving_standing = {3, 5}}
}, 0.2, true)
assert(math.abs(moving_x - 0.6) < 0.000001, 'moving X spread')
assert(math.abs(moving_y - 1.0) < 0.000001, 'moving Y spread')

local fallback_x, fallback_y = HenchmenU37.calculate_weapon_spread_axes({
    spread = {standing = 2}
}, 0.5, true)
assert(fallback_x == 1 and fallback_y == 1, 'moving pose must fall back to standing')

local modified_x, modified_y = HenchmenU37.calculate_weapon_spread_axes({
    spread = {standing = {2, 4}}
}, 0.5, false, {0.8, 0.25})
assert(math.abs(modified_x - 0.8) < 0.000001, 'part spread_multi X')
assert(math.abs(modified_y - 0.5) < 0.000001, 'part spread_multi Y')

local missing_x, missing_y = HenchmenU37.calculate_weapon_spread_axes({}, 0.5, false)
assert(missing_x == 3 and missing_y == 3, 'missing spread data fallback')
print('weapon-spread harness: PASS')
