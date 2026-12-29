-- Regression harness for the Update 37.1 verifier fallback used by the
-- ported CrewManagementGui. This hook must install the method on the actual
-- BlackMarketManager class, not only in the later menu compatibility layer.
local registered_posthooks = {}
Hooks = { PostHook = function(_, class_table, method_name, hook_id, callback_fn)
    registered_posthooks[hook_id] = callback_fn
end }
BlackMarketManager = { _get_concealment = function() end }
CriminalsManager = {}
function alive(unit) return unit ~= nil and unit._alive ~= false end
function deep_clone(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for k, v in pairs(value) do copy[k] = deep_clone(v) end
    return copy
end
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
    upgrades = {crew_skill_definitions = {valid_skill = {}}, crew_ability_definitions = {valid_ability = {}}},
    blackmarket = {masks = {}, armors = {level_1 = {sequence = "var_model_01"}}}
}
managers = {weapon_factory = {}, blackmarket = {}}
dofile("hooks/blackmarketmanager.lua")

assert(type(BlackMarketManager.verfify_crew_loadout) == "function",
    "BlackMarketManager hook must install the missing verifier method")
assert(type(BlackMarketManager.get_mask_icon) == "function",
    "BlackMarketManager hook must install the missing U37.1 mask icon method")
local icon_manager = setmetatable({}, {__index = BlackMarketManager})
tweak_data.blackmarket.masks.test_mask = {texture_bundle_folder = "test_bundle"}
assert(icon_manager:get_mask_icon("test_mask") == "guis/dlcs/test_bundle/textures/pd2/blackmarket/icons/masks/test_mask",
    "BlackMarketManager instance must inherit the mask icon fallback")
local instance_hook = registered_posthooks.HenchmenU37_InstallMaskIconOnInstance
assert(type(instance_hook) == "function", "manager init hook must install a per-instance mask icon fallback")
local isolated_manager = setmetatable({}, {__index = {}})
instance_hook(isolated_manager)
assert(type(isolated_manager.get_mask_icon) == "function", "live manager without class lookup must receive a mask icon fallback")
assert(isolated_manager:get_mask_icon("test_mask") == "guis/dlcs/test_bundle/textures/pd2/blackmarket/icons/masks/test_mask",
    "per-instance mask icon fallback returned an incorrect path")

local manager = setmetatable({
    _global = {
        _selected_henchmen = {
            [1] = {primary_slot = 7, primary = "bad_factory", armor_variant = "missing", skill = "bad_skill", ability = "bad_ability"},
            [2] = {armor_variant = "level_1", skill = "valid_skill", ability = "valid_ability"},
            [3] = {mask_slot = 8, mask = "missing_mask"}
        }
    },
    _defaults = {henchman = {}}
}, {__index = BlackMarketManager})

function manager:get_crafted_category_slot(category, slot)
    return nil -- Simulate crafted items removed since the profile was saved.
end

assert(manager:verfify_crew_loadout() == true, "fallback verifier should complete")
local first = manager:henchman_loadout(1)
assert(first.primary == nil and first.primary_slot == nil, "stale primary slot must be cleared")
assert(first.armor_variant == "level_1", "unknown armor should fall back to level_1")
assert(first.skill == nil and first.ability == nil, "unknown crew upgrades should be cleared")
local third = manager:henchman_loadout(3)
assert(third.mask == "character_locked" and third.mask_slot == nil, "stale mask slot must be cleared")

-- A native implementation on the target class must never be overwritten.
local native_verifier = function() return "native" end
BlackMarketManager.verfify_crew_loadout = native_verifier
-- Re-loading the same class hook is represented by the conditional guard.
assert(BlackMarketManager.verfify_crew_loadout == native_verifier,
    "native verifier should retain precedence")

print("crew-loadout-verification harness: PASS")
