-- Regression harness for texture switches assigned after the vanilla preview callback.
function alive(unit) return unit ~= nil and unit._alive ~= false end
Hooks = {PostHook = function() end}
MenuSceneManager = {}
local original_callback_count = 0
function MenuSceneManager:clbk_weapon_base_unit_loaded(params)
    original_callback_count = original_callback_count + 1
    return "native-result"
end
function MenuSceneManager:set_character_equipped_weapon(owner, factory_id, blueprint, weapon_type)
    self._weapon_units[owner:key()] = self._weapon_units[owner:key()] or {}
    self._weapon_units[owner:key()][weapon_type] = {unit = self.test_weapon_unit}
    self:clbk_weapon_base_unit_loaded({owner = owner, type = weapon_type})
end

dofile("hooks/menuscenemanager.lua")

local applied_switches
local apply_count = 0
local weapon_base = {
    set_texture_switches = function(_, value) applied_switches = value end,
    apply_texture_switches = function() apply_count = apply_count + 1 end
}
local weapon_unit = {
    _alive = true,
    base = function() return weapon_base end
}
local owner = {_alive = true, key = function() return 301 end}
local scene = setmetatable({
    _weapon_units = {},
    test_weapon_unit = weapon_unit
}, {__index = MenuSceneManager})
local switches = {optic_part = "2 3", grip_part = "4 5"}
scene:_hu37_set_preview_weapon(owner, "factory_id", {"optic_part", "grip_part"}, "primary", switches)
assert(original_callback_count == 1, "vanilla resource callback should still run")
assert(applied_switches == switches, "preview should receive the saved texture-switch map")
assert(apply_count == 1, "texture switches should be applied after the assembly callback")
assert(scene._hu37_pending_texture_switches[301] == nil, "completed callback should clear pending data")
print("preview-texture-switch harness: PASS")
