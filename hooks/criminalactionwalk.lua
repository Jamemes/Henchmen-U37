-- U37.1 player-equivalent movement for crew only.
-- PlayerStandard uses one speed in every horizontal direction; apply the
-- selected armor and equipped weapon category exactly once. Personal
-- player skills, temporary buffs and hostages are not inherited by AI.
local native_max = CriminalActionWalk._get_max_walk_speed
local native_current = CriminalActionWalk._get_current_max_walk_speed

local function unit_for(action)
    return action._unit or action._common_data and action._common_data.unit
end

local function armor_multiplier(unit)
    local base = unit:base()
    local armor_id = base and (base._hu37_armor_variant or base._hu37_loadout and base._hu37_loadout.armor_variant)
    local armors = tweak_data.blackmarket and tweak_data.blackmarket.armors or {}
    local armor = armors[armor_id or "level_1"] or armors.level_1
    local level = armor and armor.upgrade_level or 1
    local upgrades = tweak_data.upgrades and tweak_data.upgrades.values
    local body = upgrades and upgrades.player and upgrades.player.body_armor
    return body and body.movement and body.movement[level] or 1
end

local function weapon_multiplier(unit)
    local inventory = unit:inventory()
    local weapon = inventory and inventory:equipped_unit()
    local base = alive(weapon) and weapon:base()
    local td = base and base._hu37_weapon_id and tweak_data.weapon[base._hu37_weapon_id]
    if not td and base and base.weapon_tweak_data then td=base:weapon_tweak_data() end
    local penalties = tweak_data.upgrades and tweak_data.upgrades.weapon_movement_penalty
    return td and penalties and penalties[td.category] or 1
end

local function player_speed(action)
    local unit = unit_for(action)
    if not alive(unit) then return nil end
    local player = tweak_data.player and tweak_data.player.movement_state
    local speed = player and player.standard and player.standard.movement and player.standard.movement.speed
    if not speed then return nil end
    local haste = action._haste
    if haste~="walk" and haste~="run" and haste~="sprint" then return nil end
    local anim = action._ext_anim or {}
    local max
    if anim.pose=="crouch" or anim.crouch then
        max=speed.CROUCHING_MAX
    elseif haste=="run" or haste=="sprint" then
        max=speed.RUNNING_MAX
    else
        max=speed.STANDARD_MAX
    end
    if type(max)~="number" then return nil end
    return max*armor_multiplier(unit)*weapon_multiplier(unit)
end

-- CopActionWalk:_init consumes a direction table for run-start animation
-- playback; _nav_chk_walk and stop animation use the scalar getter.
function CriminalActionWalk:_get_max_walk_speed()
    local speed=player_speed(self)
    if not speed then return native_max(self) end
    return {fwd=speed,bwd=speed,strafe=speed,l=speed,r=speed}
end

function CriminalActionWalk:_get_current_max_walk_speed(move_dir)
    local speed=player_speed(self)
    if not speed then return native_current(self,move_dir) end
    return speed
end
