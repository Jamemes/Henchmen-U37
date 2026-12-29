-- Crew Eager uses the same speed conversion as the modern game. On Update
-- 37.1 NewRaycastWeaponBase builds an additive multiplier before conversion;
-- the legacy RaycastWeaponBase uses multiplicative duration factors.
local function _crew_reload_value()
    return managers.player:upgrade_value("team", "crew_faster_reload", 1)
end

function NewRaycastWeaponBase:reload_speed_multiplier()
    local multiplier = 1
    multiplier = multiplier + (1 - managers.player:upgrade_value(self:weapon_tweak_data().category, "reload_speed_multiplier", 1))
    multiplier = multiplier + (1 - managers.player:upgrade_value("weapon", "passive_reload_speed_multiplier", 1))
    multiplier = multiplier + (1 - managers.player:upgrade_value(self._name_id, "reload_speed_multiplier", 1))

    if self._setup and alive(self._setup.user_unit) and self._setup.user_unit:movement() then
        local morale_boost_bonus = self._setup.user_unit:movement():morale_boost()
        if morale_boost_bonus then
            multiplier = multiplier + (1 - morale_boost_bonus.reload_speed_bonus)
        end
    end

    multiplier = multiplier + (1 - _crew_reload_value())
    return self:_convert_add_to_mul(multiplier)
end

local _hu37_old_raycast_reload = RaycastWeaponBase.reload_speed_multiplier
function RaycastWeaponBase:reload_speed_multiplier(...)
    local multiplier = _hu37_old_raycast_reload(self, ...)
    return multiplier / math.max(0.01, _crew_reload_value())
end
