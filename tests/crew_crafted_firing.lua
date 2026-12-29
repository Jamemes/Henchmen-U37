-- Run from Henchmen-U37 root with Lua.
local now=10
Application={time=function() return now end}
local V={}
function V:cross() return self end
function V:normalized() return self end
Vector3=function() return setmetatable({}, {__index=V}) end
mvector3={set=function()end,multiply=function()end,add=function()end,copy=function()return Vector3()end}
math.UP=Vector3()
alive=function(x) return x~=nil and x~=false end
Idstring=function(x)return x end
local collision_damage, shots, queued
local enemy={in_slot=function(_,slot) return slot=="characters" end}
local ray={unit=enemy,distance=100,position=Vector3(),ray=Vector3()}
World={raycast=function() return ray end}
InstantBulletBase={on_collision=function(_,r,gun,user,damage) collision_damage=damage; shots=(shots or 0)+1; return true end}
managers={weapon_factory={
 get_factory_id_by_weapon_id=function(_,id)return "player_"..id end,
 get_stats=function(_,id) assert(id=="player_m95"); return {damage=-2} end,
 has_perk=function()return false end,
 get_ammo_data_from_weapon=function()return {} end
},slot={get_mask=function(_,x)return x end},game_play_central={queue_fire_raycast=function()queued=true end}}
tweak_data={weapon={stats={damage={1,1.1,1.2,1.3,1.4,1.5,1.6,1.75,2,2.25,2.5,2.75,3,3.25,3.5,3.75,4,4.25,4.5,4.75,5,5.5,6,6.5,7,7.5,8,8.5,9,9.5,10,10.5,11,11.5,12}},factory={player_m95={}},
 m95={FIRE_MODE="single",fire_mode_data={fire_rate=1.5},single={fire_rate=20},DAMAGE=1,stats={damage=35},stats_modifiers={damage=24},can_shoot_through_enemy=true,can_shoot_through_shield=true,can_shoot_through_wall=true,armor_piercing_chance=1}, npc={DAMAGE=1}, test_auto={FIRE_MODE="auto",fire_mode_data={fire_rate=.125}}}}
RaycastWeaponBase={fire=function()return "native" end}
NewNPCRaycastWeaponBase={trigger_held=function()return "native held" end,_get_spread=function()return 0,0 end,_fire_raycast=function()return "native ray" end,
 update_damage=function(self)self._damage=1 end, weapon_tweak_data=function(self)return tweak_data.weapon[self._name_id] end,
 singleshot=function(self,...) return self:fire(...) end,stop_autofire=function(self) self.stopped=true end}
CopActionShoot={update=function(self,t)
 assert(not self._automatic_weap,"Thanatos should take the native single-shot branch")
 self._weapon_base:singleshot(Vector3(),Vector3(),0.2)
 if self._weapon_base._hu37_last_shot_time==now then self._shoot_t=t+.1 end
end}
dofile("hooks/newnpcraycastweaponbase.lua")
dofile("hooks/copactionshoot.lua")
local gun=setmetatable({_hu37_weapon_id="m95",_hu37_use_player_stats=true,_name_id="npc",_factory_id="npc_m95",_blueprint={"barrel"},_setup={user_unit={},ignore_units={}},_character_slotmask="characters",_bullet_class=InstantBulletBase,_next_fire_allowed=-1000,_get_spread=function()return 0,0 end},{__index=NewNPCRaycastWeaponBase})
gun:update_damage();assert(gun._damage==264,"damage lookup + modifier");assert(gun._armor_piercing_chance==1 and gun._can_shoot_through_enemy)
gun:set_team_ai_ap_rounds(true);gun:set_team_ai_ap_rounds(false);assert(gun._can_shoot_through_enemy)
assert(gun:hu37_crafted_fire_mode()=="single" and gun:hu37_crafted_fire_interval()==1.5)
local action=setmetatable({_weapon_base=gun,_automatic_weap=true,_autofiring=3},{__index=CopActionShoot})
action:update(now);assert(shots==1 and collision_damage==264 and queued and gun.stopped and action._shoot_t==11.5)
now=10.1;gun:trigger_held(Vector3(),Vector3(),0.2);assert(shots==1)
now=11.49;gun:singleshot(Vector3(),Vector3(),0.2);assert(shots==1)
now=11.5;gun:singleshot(Vector3(),Vector3(),0.2);assert(shots==2)
local vanilla=setmetatable({_name_id="npc"},{__index=NewNPCRaycastWeaponBase});assert(vanilla:trigger_held()=="native held");assert(vanilla:fire()=="native")
local auto=setmetatable({_hu37_weapon_id="test_auto",_hu37_use_player_stats=true,_name_id="npc"},{__index=NewNPCRaycastWeaponBase})
assert(auto:hu37_crafted_fire_mode()=="auto" and auto:hu37_crafted_fire_interval()==.125)
print("PASS: selected damage, penetration, NPC single-mode dispatch, central cadence and native fallback")
