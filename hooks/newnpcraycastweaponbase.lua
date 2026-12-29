-- Update 37.1's NPC weapon base intentionally skips several fields initialized
-- by RaycastWeaponBase:init. Keep the native NPC path for untouched guns, but
-- feed crafted guns their real fire rate, spread, pellet count and damage data.

local _old_npc_trigger_held = NewNPCRaycastWeaponBase.trigger_held
local _old_npc_get_spread = NewNPCRaycastWeaponBase._get_spread
local _old_npc_fire = RaycastWeaponBase.fire
local _old_npc_fire_raycast = NewNPCRaycastWeaponBase._fire_raycast
local hu37_to = Vector3()
local hu37_direction = Vector3()
local hu37_ray_from = Vector3()

-- The current game exposes this setter on NewNPCRaycastWeaponBase. Update 37.1
-- has the underlying shoot-through queue but lacks the Team AI AP switch.
function NewNPCRaycastWeaponBase:set_team_ai_ap_rounds(state)
    if not self._hu37_shoot_through_defaults_captured then
        self._hu37_original_can_shoot_through_enemy = self._can_shoot_through_enemy and true or false
        self._hu37_original_can_shoot_through_shield = self._can_shoot_through_shield and true or false
        self._hu37_original_can_shoot_through_wall = self._can_shoot_through_wall and true or false
        self._hu37_shoot_through_defaults_captured = true
    end

    self._is_team_ai = true
    self._has_ap_rounds = state and true or false
    self._use_armor_piercing = self._has_ap_rounds
    self._can_shoot_through_enemy = self._has_ap_rounds or self._hu37_original_can_shoot_through_enemy
    self._can_shoot_through_shield = self._has_ap_rounds or self._hu37_original_can_shoot_through_shield
    self._can_shoot_through_wall = self._has_ap_rounds or self._hu37_original_can_shoot_through_wall
end

-- Crafted stats are looked up from the selected player weapon, not the NPC
-- template. U37's player base resolves stats.damage through the shared lookup
-- array and multiplies the resulting value by stats_modifiers.damage.
local old_update_damage = NewNPCRaycastWeaponBase.update_damage

local function hu37_player_weapon_data(weapon)
    return tweak_data.weapon[weapon._hu37_weapon_id or weapon._name_id] or {}
end

local function hu37_player_factory(weapon)
    local manager = managers.weapon_factory
    if manager and manager.get_factory_id_by_weapon_id then
        local ok, id = pcall(manager.get_factory_id_by_weapon_id, manager, weapon._hu37_weapon_id)
        if ok and id and tweak_data.weapon.factory and tweak_data.weapon.factory[id] then
            return id
        end
    end
    return weapon._factory_id
end

function NewNPCRaycastWeaponBase:hu37_crafted_fire_mode()
    local data = hu37_player_weapon_data(self)
    local factory = managers.weapon_factory
    if factory and factory.has_perk and self._blueprint then
        local factory_id = hu37_player_factory(self)
        if factory:has_perk("fire_mode_auto", factory_id, self._blueprint) then return "auto" end
        if factory:has_perk("fire_mode_single", factory_id, self._blueprint) then return "single" end
    end
    return data.FIRE_MODE == "auto" and "auto" or "single"
end

function NewNPCRaycastWeaponBase:hu37_crafted_fire_interval()
    local data = hu37_player_weapon_data(self)
    local mode = self:hu37_crafted_fire_mode()
    -- U37 Thanatos has single.fire_rate=20, but the actual player firing
    -- cadence uses fire_mode_data.fire_rate=1.5; use that same field first.
    return math.max(0.01, tonumber(data.fire_mode_data and data.fire_mode_data.fire_rate)
        or tonumber(data[mode] and data[mode].fire_rate) or 1)
end

function NewNPCRaycastWeaponBase:update_damage(...)
    if not self._hu37_use_player_stats then
        if old_update_damage then return old_update_damage(self, ...) end
        return
    end
    local data = hu37_player_weapon_data(self)
    local manager = managers.weapon_factory
    local factory_id = hu37_player_factory(self)
    local parts = {}
    if manager and manager.get_stats and factory_id and self._blueprint then
        local ok, result = pcall(manager.get_stats, manager, factory_id, self._blueprint)
        if not ok and factory_id ~= self._factory_id then
            ok, result = pcall(manager.get_stats, manager, self._factory_id, self._blueprint)
        end
        if ok and type(result) == "table" then parts = result end
    end
    local levels = tweak_data.weapon.stats and tweak_data.weapon.stats.damage
    local index = data.stats and tonumber(data.stats.damage)
    local damage = tonumber(data.DAMAGE) or 1
    if index and levels and #levels > 0 then
        index = math.max(1, math.min(#levels, math.floor(index + (tonumber(parts.damage) or 0))))
        damage = levels[index] or damage
        damage = damage * (data.stats_modifiers and data.stats_modifiers.damage or 1)
    end
    self._damage = damage
    self._hu37_damage_blueprint = self._blueprint
    self._hu37_damage_factory = self._factory_id
    self._hu37_damage_weapon_id = self._hu37_weapon_id
    -- Refresh the selected weapon's intrinsic penetration flags, preserving
    -- the existing Team AI AP skill and any explicit crafted-ammo overrides.
    if manager and manager.get_ammo_data_from_weapon and factory_id and self._blueprint then
        local ok, ammo = pcall(manager.get_ammo_data_from_weapon, manager, factory_id, self._blueprint)
        if ok then self._ammo_data = ammo or {} end
    end
    local ammo = self._ammo_data or {}
    for _, kind in ipairs({"enemy", "shield", "wall"}) do
        local key = "can_shoot_through_" .. kind
        local native = ammo[key]
        if native == nil then native = data[key] end
        self["_hu37_original_" .. key] = native and true or false
        self["_" .. key] = self._has_ap_rounds or native and true or false
    end
    self._hu37_shoot_through_defaults_captured = true
    self._armor_piercing_chance = math.max(0, math.min(1,
        ((data.armor_piercing_chance or 0) + (ammo.armor_piercing_add or 0)) * (ammo.armor_piercing_mul or 1)))
end

function NewNPCRaycastWeaponBase:trigger_held(...)
    if self._hu37_use_player_stats then
        -- All crafted firing entry points share the same deadline in fire().
        return self:fire(...)
    end
    return _old_npc_trigger_held(self, ...)
end

-- Player RaycastWeaponBase:fire() consumes the local player's ammunition and
-- temporary upgrades. Team AI uses expend_ammo=false, so the crafted path keeps
-- the NPC's infinite-ammo behavior while retaining the normal effects/alerts.
function NewNPCRaycastWeaponBase:fire(from_pos, direction, dmg_mul, shoot_player, spread_mul, autohit_mul, suppr_mul, target_unit)
    if not self._hu37_use_player_stats then
        return _old_npc_fire(self, from_pos, direction, dmg_mul, shoot_player, spread_mul, autohit_mul, suppr_mul, target_unit)
    end

    local now = Application:time()
    if now < (self._next_fire_allowed or -1000) then return nil end
    if self._hu37_damage_weapon_id ~= self._hu37_weapon_id or self._hu37_damage_blueprint ~= self._blueprint or self._hu37_damage_factory ~= self._factory_id then
        self:update_damage()
    end
    -- Anchor to the actual shot time: the initial -1000 deadline must not
    -- accumulate hundreds of overdue shots or let a single-shot fire per frame.
    self._next_fire_allowed = now + self:hu37_crafted_fire_interval()
    self._hu37_last_shot_time = now

    if alive(self._obj_fire) and self._muzzle_effect_table then
        World:effect_manager():spawn(self._muzzle_effect_table)
    end
    if self._use_shell_ejection_effect and self._shell_ejection_effect_table then
        World:effect_manager():spawn(self._shell_ejection_effect_table)
    end
    if self:weapon_tweak_data().has_fire_animation then
        self:tweak_data_anim_play("fire")
    end

    local ray_result = self:_fire_raycast(self._setup.user_unit, from_pos, direction, dmg_mul, shoot_player, spread_mul, autohit_mul, suppr_mul, target_unit, nil)
    if self._alert_events and ray_result and ray_result.rays then
        self:_check_alert(ray_result.rays, from_pos, direction, self._setup.user_unit)
    end
    return ray_result
end

local function _hu37_get_part_spread_stats(weapon)
    local factory_manager = managers.weapon_factory
    local factory_id = hu37_player_factory(weapon)
    local blueprint = weapon._blueprint
    if not factory_manager or not factory_id or type(blueprint) ~= "table" or not factory_manager._part_data then
        return 0, nil
    end

    local forbidden = {}
    if type(factory_manager._get_forbidden_parts) == "function" then
        local ok, result = pcall(function()
            return factory_manager:_get_forbidden_parts(factory_id, blueprint)
        end)
        if ok and type(result) == "table" then
            forbidden = result
        end
    end

    local spread_bonus = 0
    local spread_multi
    for _, part_id in ipairs(blueprint) do
        if not forbidden[part_id] then
            local ok, part_data = pcall(function()
                return factory_manager:_part_data(part_id, factory_id)
            end)
            local stats = ok and part_data and part_data.stats
            if type(stats) == "table" then
                if type(stats.spread) == "number" then
                    spread_bonus = spread_bonus + stats.spread
                end
                if type(stats.spread_multi) == "table" then
                    spread_multi = spread_multi or {0, 0}
                    spread_multi[1] = spread_multi[1] + (tonumber(stats.spread_multi[1]) or 0)
                    spread_multi[2] = spread_multi[2] + (tonumber(stats.spread_multi[2]) or 0)
                end
            end
        end
    end

    return spread_bonus, spread_multi
end

function NewNPCRaycastWeaponBase:_get_spread(user_unit)
    if not self._hu37_use_player_stats then
        return _old_npc_get_spread(self, user_unit)
    end

    -- Match the modern NewNPCRaycastWeaponBase calculation instead of using
    -- the NPC factory's `_spread` value. The latter belongs to the NPC gun
    -- template and ignores the selected player's weapon stat and blueprint.
    local weapon_tweak = tweak_data.weapon[self._hu37_weapon_id or self._name_id] or {}
    local movement = alive(user_unit) and user_unit:movement()

    -- Update 37.1's WeaponFactoryManager:get_stats only aggregates numeric
    -- values; the modern spread_multi stat is a two-number table. Aggregate
    -- both supported values explicitly and cache them per assembled blueprint.
    if self._hu37_spread_stats_blueprint ~= self._blueprint or self._hu37_spread_stats_factory_id ~= self._factory_id then
        self._hu37_spread_stats_blueprint = self._blueprint
        self._hu37_spread_stats_factory_id = self._factory_id
        self._hu37_spread_bonus, self._hu37_spread_multi = _hu37_get_part_spread_stats(self)
    end

    local stat_data = weapon_tweak.stats
    local spread_levels = tweak_data.weapon.stats and tweak_data.weapon.stats.spread
    local base_index = type(stat_data) == "table" and tonumber(stat_data.spread)
    if base_index and type(spread_levels) == "table" and #spread_levels > 0 then
        local index = math.floor(base_index + (self._hu37_spread_bonus or 0) + 0.5)
        index = math.max(1, math.min(#spread_levels, index))
        local spread_multiplier = (tonumber(spread_levels[index]) or self._spread or 3) * (weapon_tweak.stats_modifiers and weapon_tweak.stats_modifiers.spread or 1)
        return HenchmenU37.calculate_weapon_spread_axes(weapon_tweak, spread_multiplier, movement and movement._moving, self._hu37_spread_multi)
    end

    -- Fallback for custom weapons which do not declare a spread stat index.
    return HenchmenU37.calculate_weapon_spread_axes(weapon_tweak, self._spread, movement and movement._moving, self._hu37_spread_multi)
end

function NewNPCRaycastWeaponBase:get_damage_falloff(damage, col_ray, user_unit)
    if not self._hu37_use_player_stats then
        return damage
    end

    local weapon_tweak = tweak_data.weapon[self._hu37_weapon_id or self._name_id]
    local near = weapon_tweak and weapon_tweak.damage_near
    local far = weapon_tweak and weapon_tweak.damage_far
    local ammo_data = self._ammo_data
    if ammo_data then
        if ammo_data.damage_near ~= nil then
            near = ammo_data.damage_near
        end
        if ammo_data.damage_near_mul ~= nil and near then
            near = near * ammo_data.damage_near_mul
        end
        if ammo_data.damage_far ~= nil then
            far = ammo_data.damage_far
        end
        if ammo_data.damage_far_mul ~= nil and far then
            far = far * ammo_data.damage_far_mul
        end
    end

    if near and far and far > 0 and col_ray then
        local distance = col_ray.distance or mvector3.distance(col_ray.unit:position(), user_unit:position())
        return (1 - math.min(1, math.max(0, distance - near) / far)) * damage
    end

    return damage
end

local function hu37_queue_ap_continuation(weapon, col_ray, hit_unit, user_unit, direction, dmg_mul, shoot_player, spread_mul, autohit_mul, suppr_mul, shoot_through_data, ray_distance)
    if not col_ray or not col_ray.unit or not (weapon._can_shoot_through_enemy or weapon._can_shoot_through_shield or weapon._can_shoot_through_wall) then
        return
    end

    if col_ray.distance < 0.1 or ray_distance - col_ray.distance < 50 then
        return
    end

    local has_hit_wall = shoot_through_data and shoot_through_data.has_hit_wall
    local is_shoot_through, is_shield, is_wall
    if not hit_unit then
        local is_world_geometry = col_ray.unit:in_slot(managers.slot:get_mask("world_geometry"))
        if is_world_geometry then
            is_shoot_through = not col_ray.body:has_ray_type(Idstring("ai_vision"))
            if not is_shoot_through then
                if has_hit_wall then
                    return
                end
                is_wall = true
            end
        else
            is_shield = col_ray.unit:in_slot(8) and alive(col_ray.unit:parent())
        end
    end

    if hit_unit and not weapon._can_shoot_through_enemy then return end
    if is_shield and not weapon._can_shoot_through_shield then return end
    if (is_wall or is_shoot_through) and not weapon._can_shoot_through_wall then return end
    if not hit_unit and not is_shoot_through and not is_shield and not is_wall then return end

    local ray_data = shoot_through_data or {
        kills = 0,
        from = Vector3(),
        has_hit_wall = nil
    }
    ray_data.has_hit_wall = has_hit_wall or is_wall
    ray_data.has_passed_shield = (shoot_through_data and shoot_through_data.has_passed_shield) or is_shield
    ray_data.ray_from_unit = (hit_unit or is_shield) and col_ray.unit or nil
    ray_data.ray_distance = ray_distance - col_ray.distance

    mvector3.set(ray_data.from, direction)
    mvector3.multiply(ray_data.from, is_shield and 5 or 40)
    mvector3.add(ray_data.from, col_ray.position)

    managers.game_play_central:queue_fire_raycast(
        Application:time() + 0.0125,
        weapon._unit,
        user_unit,
        ray_data.from,
        mvector3.copy(direction),
        dmg_mul,
        shoot_player,
        spread_mul,
        autohit_mul,
        suppr_mul,
        nil,
        ray_data
    )
end

function NewNPCRaycastWeaponBase:_fire_raycast(user_unit, from_pos, direction, dmg_mul, shoot_player, spread_mul, autohit_mul, suppr_mul, target_unit, shoot_through_data)
    if not self._hu37_use_player_stats then
        return _old_npc_fire_raycast(self, user_unit, from_pos, direction, dmg_mul, shoot_player)
    end

    local result = {}
    local hit_unit
    local bullet_class = self._bullet_class or InstantBulletBase
    local weapon_tweak = tweak_data.weapon[self._hu37_weapon_id or self._name_id] or {}
    local is_shotgun = weapon_tweak.category == "shotgun"
    -- The native modern NPC path uses the weapon's explicit pellet count and
    -- defaults to one ray; do not invent six pellets for an undefined gun.
    local rays = weapon_tweak.rays or 1
    if self._ammo_data and self._ammo_data.rays ~= nil then
        rays = self._ammo_data.rays
    end
    rays = math.max(1, math.floor(rays or 1))

    local spread_x, spread_y
    local spread_right, spread_up
    if not shoot_through_data then
        spread_x, spread_y = self:_get_spread(user_unit)
        spread_right = direction:cross(math.UP):normalized()
        spread_up = direction:cross(spread_right):normalized()
    end
    -- CopActionShoot supplies NPC usage falloff.dmg_mul. The selected player
    -- weapon already supplies its own damage and falloff; do not scale twice.
    local base_damage = self._damage
    local range = 20000
    if is_shotgun then
        local ammo = self._ammo_data or {}
        range = ammo.damage_far or weapon_tweak.damage_far or range
        range = range * (ammo.damage_far_mul or 1)
    end
    local ray_distance = shoot_through_data and shoot_through_data.ray_distance or range
    local ray_from_unit = shoot_through_data and alive(shoot_through_data.ray_from_unit) and shoot_through_data.ray_from_unit or nil
    local alert_rays = self._alert_events and {} or nil
    local pellet_hits = is_shotgun and {} or nil
    local pellet_directions = is_shotgun and {} or nil

    for i = 1, rays do
        mvector3.set(hu37_direction, direction)
        if spread_x and (spread_x > 0 or spread_y > 0) then
            -- Use the modern two-axis angle distribution instead of the old
            -- Update 37.1 isotropic mvector3.spread() helper.
            local theta = math.random() * 360
            local spread_angle_x = math.sin(theta) * (math.random() * spread_x) * (spread_mul or 1)
            local spread_angle_y = math.cos(theta) * (math.random() * (spread_y or spread_x)) * (spread_mul or 1)
            mvector3.add(hu37_direction, spread_right * math.rad(spread_angle_x))
            mvector3.add(hu37_direction, spread_up * math.rad(spread_angle_y))
        end

        mvector3.set(hu37_to, hu37_direction)
        mvector3.multiply(hu37_to, ray_distance)
        mvector3.add(hu37_to, from_pos)

        local col_ray = (ray_from_unit or World):raycast("ray", from_pos, hu37_to, "slot_mask", self._bullet_slotmask, "ignore_unit", self._setup.ignore_units)
        if shoot_through_data and shoot_through_data.has_hit_wall and col_ray then
            mvector3.set(hu37_ray_from, col_ray.ray)
            mvector3.multiply(hu37_ray_from, -5)
            mvector3.add(hu37_ray_from, col_ray.position)
            local ray_blocked = World:raycast("ray", hu37_ray_from, shoot_through_data.from, "slot_mask", self._bullet_slotmask, "ignore_unit", self._setup.ignore_units, "report")
            if ray_blocked then
                col_ray = nil
            end
        end
        local current_hit
        if alert_rays and col_ray then
            table.insert(alert_rays, col_ray)
        end

        if col_ray then
            if pellet_hits and col_ray.unit:in_slot(self._character_slotmask) then
                local character_damage = col_ray.unit:character_damage()
                if character_damage and character_damage.is_head then
                    local key = col_ray.unit:key()
                    local previous = pellet_hits[key]
                    if not previous or character_damage:is_head(col_ray.body) then
                        pellet_hits[key] = col_ray
                        pellet_directions[key] = mvector3.copy(hu37_direction)
                    end
                else
                    local damage = self:get_damage_falloff(base_damage, col_ray, user_unit)
                    local hit = bullet_class:on_collision(col_ray, self._unit, user_unit, damage)
                    current_hit = hit
                    hit_unit = hit or hit_unit
                end
            elseif col_ray.unit:in_slot(self._character_slotmask) then
                local damage = self:get_damage_falloff(base_damage, col_ray, user_unit)
                local hit = bullet_class:on_collision(col_ray, self._unit, user_unit, damage)
                current_hit = hit
                hit_unit = hit or hit_unit
            elseif shoot_player and self._hit_player and self:damage_player(col_ray, from_pos, hu37_direction) then
                local damage = self:get_damage_falloff(base_damage, col_ray, user_unit)
                InstantBulletBase:on_hit_player(col_ray, self._unit, user_unit, damage)
            else
                local damage = self:get_damage_falloff(base_damage, col_ray, user_unit)
                local hit = bullet_class:on_collision(col_ray, self._unit, user_unit, damage)
                current_hit = hit
                hit_unit = hit or hit_unit
            end
        elseif not col_ray and shoot_player and self._hit_player then
            local hit, ray_data = self:damage_player(col_ray, from_pos, hu37_direction)
            if hit then
                local damage = ray_data and self:get_damage_falloff(base_damage, ray_data, user_unit) or base_damage
                InstantBulletBase:on_hit_player(ray_data, self._unit, user_unit, damage)
            end
        end

        if not col_ray or col_ray.distance > 600 then
            self:_spawn_trail_effect(hu37_direction, col_ray)
        end
        if not pellet_hits then
            hu37_queue_ap_continuation(self, col_ray, current_hit, user_unit, hu37_direction, dmg_mul, shoot_player, spread_mul, autohit_mul, suppr_mul, shoot_through_data, ray_distance)
        end
    end

    -- Match PAYDAY's shotgun behavior: each target receives one pellet hit per
    -- shot, preferring a head hit when several pellets hit the same character.
    if pellet_hits then
        for key, col_ray in pairs(pellet_hits) do
            local damage = self:get_damage_falloff(base_damage, col_ray, user_unit)
            local hit = bullet_class:on_collision(col_ray, self._unit, user_unit, damage)
            hit_unit = hit or hit_unit
            hu37_queue_ap_continuation(self, col_ray, hit, user_unit, pellet_directions[key] or direction, dmg_mul, shoot_player, spread_mul, autohit_mul, suppr_mul, shoot_through_data, ray_distance)
        end
    end

    result.hit_enemy = hit_unit
    if alert_rays then
        result.rays = alert_rays
    end
    return result
end
