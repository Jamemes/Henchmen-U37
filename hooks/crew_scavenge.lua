-- Crew Scavenger increases the ammunition collected from pickups, after the
-- weapon's native ammo-data and player pickup multipliers have been applied.
local _old_add_ammo = RaycastWeaponBase.add_ammo
function RaycastWeaponBase:add_ammo(...)
    local crew_bonus = managers.player:crew_ability_upgrade_value("crew_scavenge", 0)
    if crew_bonus <= 0 then
        return _old_add_ammo(self, ...)
    end
    if self:ammo_max() then
        return false
    end

    local multiplier_min = 1
    local multiplier_max = 1
    if self._ammo_data and self._ammo_data.ammo_pickup_min_mul then
        multiplier_min = self._ammo_data.ammo_pickup_min_mul
    else
        multiplier_min = managers.player:upgrade_value("player", "pick_up_ammo_multiplier", 1)
        multiplier_min = multiplier_min + (managers.player:upgrade_value("player", "pick_up_ammo_multiplier_2", 1) - 1)
    end
    if self._ammo_data and self._ammo_data.ammo_pickup_max_mul then
        multiplier_max = self._ammo_data.ammo_pickup_max_mul
    else
        multiplier_max = managers.player:upgrade_value("player", "pick_up_ammo_multiplier", 1)
        multiplier_max = multiplier_max + (managers.player:upgrade_value("player", "pick_up_ammo_multiplier_2", 1) - 1)
    end

    local pickup_multiplier = 1 + crew_bonus
    local add_amount = math.max(0, math.round(math.lerp(
        self._ammo_pickup[1] * multiplier_min * pickup_multiplier,
        self._ammo_pickup[2] * multiplier_max * pickup_multiplier,
        math.random()
    )))
    self:set_ammo_total(math.clamp(self:get_ammo_total() + add_amount, 0, self:get_ammo_max()))
    if Application:production_build() then
        managers.player:add_weapon_ammo_gain(self._name_id, add_amount)
    end
    return true
end
