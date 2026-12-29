-- Update 37.1 TeamAI is incapacitated by a SPOOC without the modern
-- counter-strike hook. Reuse the native melee animation redirect and cooldown.
local _old_on_spooced = TeamAIMovement.on_SPOOCed
function TeamAIMovement:on_SPOOCed(enemy_unit, ...)
    local cooldown_id = "crew_ai_counter_strike"
    if managers.player:has_category_upgrade("team", cooldown_id)
        and managers.player:is_custom_cooldown_not_active("team", cooldown_id) then
        local cooldown = managers.player:crew_ability_upgrade_value(cooldown_id, 360)
        managers.player:start_custom_cooldown("team", cooldown_id, cooldown)
        local char_tweak = self._unit:base():char_tweak()
        local melee_weapon = char_tweak and char_tweak.melee_weapon or "weapon"
        self:play_redirect(melee_weapon == "weapon" and "melee" or "melee_item")
        return "countered"
    end
    return _old_on_spooced(self, enemy_unit, ...)
end
