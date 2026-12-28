-- Update 37.1 lacks the later fixed_health_regen pipeline used by Crew Regen.
-- Preserve its native percentage regeneration and add the crew skill as flat HP
-- on the same five-second regeneration tick.
local _hu37_old_upd_health_regen = PlayerDamage._upd_health_regen
function PlayerDamage:_upd_health_regen(t, dt)
    if self._health_regen_update_timer then
        self._health_regen_update_timer = self._health_regen_update_timer - dt
        if self._health_regen_update_timer <= 0 then
            self._health_regen_update_timer = nil
        end
    end

    if not self._health_regen_update_timer then
        local regen_rate = managers.player:health_regen()
        local fixed_regen = managers.player:upgrade_value("team", "crew_health_regen", 0)
        local max_health = self:_max_health()
        if (regen_rate > 0 or fixed_regen > 0) and max_health > self:get_real_health() then
            self:change_health(max_health * regen_rate + fixed_regen)
            self._health_regen_update_timer = 5
        end
    end
end
