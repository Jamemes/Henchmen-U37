-- Standalone regression for U37 crew preview and inventory lifecycle.
-- Run from repository root: lua tests/preview_lifecycle.lua
function Idstring(x)return x end
function alive(x)return type(x)=="table" and not x.deleted end
function deep_clone(x)if type(x)~="table" then return x end local o={}for k,v in pairs(x)do o[k]=deep_clone(v)end return o end
function callback(obj,cls,method,p)return function(...)return cls[method](obj,p,...)end end
function Vector3()return {}end
function Rotation()return {}end
Hooks={PostHook=function()end,PreHook=function()end}
Network={is_server=function()return true end}
DynamicResourceManager={DYN_RESOURCES_PACKAGE="p"}
Global={level_data={level_id="bank"}}
CriminalsManager={convert_old_to_new_character_workname=function(n)return ({russian="dallas",german="wolf",spanish="hoxton"})[n] or n end}
local function unit(name,key)
 local o={_key=key or name,_name=name,enabled=true}
 function o:key()return self._key end
 function o:name()return self._name end
 function o:children()return{}end
 function o:unlink()end
 function o:set_slot()self.deleted=true end
 function o:set_position()end
 function o:set_rotation()end
 function o:damage()return {has_sequence=function()return true end,run_sequence_simple=function()end}end
 function o:base()return self._base or {}end
 function o:get_object()return {position=function()return{}end,rotation=function()return{}end,name=function()return"head"end}end
 function o:orientation_object()return {name=function()return"orientation"end}end
 function o:link()end
 return o
end
local requests={}
local dyn={DYN_RESOURCES_PACKAGE="p",load=function(self,kind,path,pkg,fn) requests[#requests+1]={path=path,fn=fn}end,
 unload=function()end,is_resource_ready=function()return true end}
local loadout={mask="character_locked"}
local character_data={mask_obj="wolf_mask",mask_id="character_locked"}
local bm={preferred_henchmen=function()return "german"end,henchman_loadout=function()return loadout end,character_mask_on_sequence_by_character_name=function()return nil end}
managers={dyn_resource=dyn,blackmarket=bm,weapon_factory={
 get_default_blueprint_by_factory_id=function()return{"base"}end,
 get_weapon_id_by_factory_id=function()return"mp5"end},
 criminals={character_name_by_unit=function()return"german"end,character_data_by_name=function()return character_data end}}
tweak_data={criminals={characters={}},blackmarket={characters={locked={menu_unit="dummy",wolf={sequence="wolf"}}},
 masks={character_locked={wolf="wolf_mask"},custom={unit="custom_mask"}}},
 weapon={factory={wpn_fps_smg_mp5={unit="mp5_preview"}},mp5={category="assault_rifle"}},
 character={german={weapon={weapons_of_choice={primary="native_mp5"}}}}}
World={delete_unit=function(self,u)u.deleted=true end,spawn_unit=function(self,n)return unit(n)end}
HenchmenU37={apply_armor_variant=function()end,clear_armor_variant_cache=function()end}
MenuSceneManager={}
local mask_calls,pose_calls=0,0
function MenuSceneManager:_delete_character_weapon(u,slot)local w=self._weapon_units[u:key()] if w then w[slot]=nil end end
function MenuSceneManager:set_character_mask(path,u,peer,id,cb)
 mask_calls=mask_calls+1
 self._mask_units[u:key()]={mask_name=path,mask_id=id,ready_clbk=cb}
end
function MenuSceneManager:_set_character_and_outfit_visibility(u,v)u.enabled=v end
function MenuSceneManager:_set_unit_enabled_tree(u,v)u.enabled=v end
function MenuSceneManager:_chk_character_visibility(u)u.enabled=false end
function MenuSceneManager:_set_character_unit_pose()pose_calls=pose_calls+1 end
function MenuSceneManager:clbk_mask_unit_loaded()end
function MenuSceneManager:clbk_weapon_base_unit_loaded(p)
 local r=self._weapon_units[p.owner:key()][p.type]
 r.unit=unit("gun")
 self:_chk_character_visibility(p.owner)
end
function MenuSceneManager:clbk_weapon_assembly_complete(p)
 self._weapon_units[p.owner:key()][p.type].assembly_complete=true
 self:_chk_character_visibility(p.owner)
end
function MenuSceneManager:pre_unload()end
CopInventory={add_unit=function()end}
TeamAIInventory={_unload_mask=function(self)self._mask_unit_name=nil end}
function TeamAIInventory:_reset_mask_visibility()self:set_mask_visibility(self._mask_visibility)end
function TeamAIInventory:equipped_selection()return self._equipped_selection end
function TeamAIInventory:add_unit_by_name(name,equip)
 -- Wolf's native MP5 is logically primary but actually uses slot 1.
 self._available_selections[1]={unit=unit(name)}
 if equip then self._equipped_selection=1 end
end
function TeamAIInventory:remove_selection(i)self._available_selections[i]=nil end
function TeamAIInventory:is_selection_available(i)return self._available_selections[i]~=nil end
function TeamAIInventory:equip_selection(i)self._equipped_selection=i end
function TeamAIInventory:_call_listeners()end
HuskTeamAIInventory={}
dofile("hooks/menuscenemanager.lua")
dofile("hooks/teamaiinventory.lua")
dofile("hooks/huskteamaiinventory.lua")
local mannequin=unit("dummy","crew")
local scene=setmetatable({_hu37_henchmen_characters={mannequin},_mask_units={},_weapon_units={},_character_visibilities={},
 _global_poses={assault_rifle={"rifle_pose"}},get_henchmen_positioning=function()return{},{}end},{__index=MenuSceneManager})
assert(scene:set_henchmen_profile_preview(1))
assert(scene._mask_units.crew.mask_name=="wolf_mask" and scene._mask_units.crew.mask_id=="character_locked")
assert(scene._weapon_units.crew.primary.name=="mp5_preview" and not scene._weapon_units.crew.secondary)
assert(mannequin.enabled and mask_calls==1 and pose_calls==1 and #requests==1)
assert(scene:set_henchmen_profile_preview(1))
assert(mask_calls==1 and pose_calls==1 and #requests==1)
loadout.mask="custom"
scene:set_henchmen_profile_preview(1)
assert(mask_calls==2 and pose_calls==1 and #requests==1 and mannequin.enabled)
local old=requests[1]
scene:_hu37_set_preview_weapon(mannequin,"wpn_fps_smg_mp5",{"new"},"primary",{})
old.fn(true,"unit",old.path)
assert(not scene._weapon_units.crew.primary.unit)
requests[2].fn(true,"unit",requests[2].path)
assert(scene._weapon_units.crew.primary.unit and mannequin.enabled and not scene._weapon_units.crew.primary.unit.enabled)
scene:set_henchmen_visible(false,1)
assert(not mannequin.enabled)
loadout.mask="character_locked"
scene:set_henchmen_profile_preview(1)
assert(not mannequin.enabled)
scene:set_henchmen_visible(true,1)
assert(mannequin.enabled)

local owner=unit("bot")
owner._base={_tweak_table="german"}
local custom=unit("custom_gun")
custom._base={_hu37_use_player_stats=true}
local inv=setmetatable({_unit=owner,_available_selections={[2]={unit=custom},[1]={unit=unit("extra")}},_equipped_selection=2,_mask_visibility=true},{__index=TeamAIInventory})
assert(inv:restore_henchman_default_weapon("primary",true))
assert(inv._available_selections[1].unit:name()=="native_mp5" and not inv._available_selections[2])
assert(inv:restore_henchman_default_weapon("secondary",false))
assert(inv._available_selections[1].unit:name()=="native_mp5")
inv:preload_mask()
local first=requests[#requests]
character_data.mask_obj={bank="new_mask",default="fallback"}
inv:preload_mask()
first.fn(true)
assert(not inv._mask_unit_loaded)
requests[#requests].fn(true)
assert(inv._mask_unit_loaded and inv._mask_unit:name()=="new_mask")
assert(HuskTeamAIInventory.preload_mask==TeamAIInventory.preload_mask)
assert(HuskTeamAIInventory.restore_henchman_default_weapon==TeamAIInventory.restore_henchman_default_weapon)
print("PASS: default masks/weapons, idempotent preview, streaming visibility, stale callbacks and native inventory restore")
