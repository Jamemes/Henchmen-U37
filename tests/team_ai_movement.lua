-- Standalone U37 player-equivalent crew movement regression.
-- Run from repository root: lua tests/team_ai_movement.lua
function alive(unit) return type(unit)=="table" and not unit.dead end
Hooks={PostHook=function() end}
BlackMarketManager={}
HenchmenU37={}
local multipliers={1.05,1.025,1,.95,.75,.65,.575}
local armors={}
for level=1,7 do armors["level_"..level]={upgrade_level=level,sequence="not_available"} end
tweak_data={
 blackmarket={armors=armors},
 player={movement_state={standard={movement={speed={STANDARD_MAX=350,RUNNING_MAX=575,CROUCHING_MAX=225}}}}},
 upgrades={values={player={body_armor={movement=multipliers}}},weapon_movement_penalty={lmg=.8}},
 weapon={crafted_lmg={category="lmg"},crafted_rifle={category="assault_rifle"}}
}
-- Native PlayerManager includes host-only perks: this must never be called.
managers={player={movement_speed_multiplier=function() error("host-only speed leaked") end}}
CopActionWalk={
 _get_max_walk_speed=function() return {fwd=111,bwd=88,strafe=99} end,
 _get_current_max_walk_speed=function() return 111 end
}
CriminalActionWalk=setmetatable({},{__index=CopActionWalk})
dofile("hooks/blackmarketmanager.lua")
dofile("hooks/criminalactionwalk.lua")
local base={_tweak_table="russian"}
local equipped_base={_hu37_weapon_id="crafted_rifle",weapon_tweak_data=function()return {category="assault_rifle"}end}
local weapon={base=function()return equipped_base end}
local inventory={equipped_unit=function()return weapon end}
local unit={key=function()return 1 end,base=function()return base end,inventory=function()return inventory end,
 damage=function()return {has_sequence=function()return false end,run_sequence_simple=function()error("missing armor visual")end}end}
local action=setmetatable({_unit=unit,_ext_anim={pose="stand"},_haste="walk"},{__index=CriminalActionWalk})
local function close(a,b)assert(math.abs(a-b)<.000001,tostring(a).." != "..tostring(b))end
for level,mult in ipairs(multipliers) do
 -- A missing visual sequence must not lose the actual armor selection.
 assert(not HenchmenU37.apply_armor_variant(unit,"level_"..level))
 assert(base._hu37_armor_variant=="level_"..level)
 action._haste="walk"; action._ext_anim.pose="stand"
 local table_speed=action:_get_max_walk_speed()
 for _,dir in ipairs({"fwd","bwd","strafe","l","r"}) do
  close(table_speed[dir],350*mult)
  close(action:_get_current_max_walk_speed(dir),350*mult)
 end
 action._haste="run"; close(action:_get_current_max_walk_speed("fwd"),575*mult)
 action._haste="sprint"; close(action:_get_current_max_walk_speed("fwd"),575*mult)
 action._ext_anim.pose="crouch"; close(action:_get_current_max_walk_speed("strafe"),225*mult)
 action._ext_anim.pose="wounded"; action._haste="walk"; close(action:_get_current_max_walk_speed("bwd"),350*mult)
end
action._ext_anim.pose="stand"; action._haste="run"
equipped_base._hu37_weapon_id="crafted_lmg"
close(action:_get_current_max_walk_speed("fwd"),575*.575*.8)
equipped_base._hu37_weapon_id=nil
equipped_base.weapon_tweak_data=function()return {category="lmg"}end
close(action:_get_current_max_walk_speed("fwd"),575*.575*.8)
equipped_base.weapon_tweak_data=function()return {category="assault_rifle"}end
close(action:_get_current_max_walk_speed("fwd"),575*.575)
-- Animation start consumes new direction table, steady and stop use scalar.
close(action:_get_max_walk_speed().fwd,action:_get_current_max_walk_speed("fwd"))
action._haste="nav_link"; assert(action:_get_current_max_walk_speed("fwd")==111)
assert(CopActionWalk._get_current_max_walk_speed({},"fwd")==111)
assert(CopActionWalk._get_max_walk_speed({}).bwd==88)
print("PASS: all seven armor levels, walk/run/crouch/direction, injured pose, LMG, native fallback and visual-independent armor")
