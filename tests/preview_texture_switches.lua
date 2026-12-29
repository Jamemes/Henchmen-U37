-- Regression harness for the U37 preview's actual async request.
function alive(unit) return type(unit) == "table" and unit._alive ~= false end
function Idstring(name) return name end
function callback(obj, cls, method, p) return function(...) return cls[method](obj,p,...) end end
Hooks = {PostHook = function() end, PreHook = function() end}
DynamicResourceManager = {DYN_RESOURCES_PACKAGE="test"}
tweak_data = {weapon={factory={factory_id={unit="units/test_weapon"}}}}
local pending
managers = {dyn_resource={load=function(_,kind,name,pkg,fn) pending=fn end}}
MenuSceneManager = {}
local original_callback_count = 0
local params
function MenuSceneManager:clbk_weapon_base_unit_loaded(p)
    original_callback_count = original_callback_count + 1
    params = p
    self._weapon_units[p.owner:key()][p.type].unit = self.test_weapon_unit
    return "native-result"
end
function MenuSceneManager:clbk_weapon_assembly_complete(p)
    self._weapon_units[p.owner:key()][p.type].assembly_complete = true
end
function MenuSceneManager:_delete_character_weapon(owner, kind)
    local w=self._weapon_units[owner:key()]
    if w then w[kind]=nil end
end
function MenuSceneManager:_chk_character_visibility() end
dofile("hooks/menuscenemanager.lua")
local applied_switches, apply_count
apply_count=0
local weapon_unit = {_alive=true,base=function()return {
    set_texture_switches=function(_,value)applied_switches=value end,
    apply_texture_switches=function()apply_count=apply_count+1 end
} end}
local owner = {_alive=true,key=function()return 301 end}
local scene = setmetatable({_weapon_units={},test_weapon_unit=weapon_unit}, {__index=MenuSceneManager})
local switches = {optic_part="2 3",grip_part="4 5"}
scene:_hu37_set_preview_weapon(owner,"factory_id",{"optic_part","grip_part"},"primary",switches)
assert(original_callback_count==0 and pending,"async resource request")
pending(true,"unit","units/test_weapon")
assert(original_callback_count==1 and applied_switches==switches and apply_count==1)
scene:clbk_weapon_assembly_complete(params)
assert(applied_switches==switches and apply_count==2 and scene._weapon_units[301].primary.assembly_complete)
-- A late old completion must not texture or finish the replacement weapon.
local previous=params
scene:_hu37_set_preview_weapon(owner,"factory_id",{"new"},"primary",{optic_part="5 6"})
scene:clbk_weapon_assembly_complete(previous)
assert(apply_count==2 and not scene._weapon_units[301].primary.assembly_complete)
print("preview-texture-switch harness: PASS")
