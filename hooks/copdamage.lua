-- Update 37.1 has no PlayerManager:on_killshot callback, so Crew Generous is
-- connected to the local player's confirmed death event here.
Hooks:PostHook(CopDamage, "_on_damage_received", "HenchmenU37_CrewGenerous", function(self, damage_info)
    if not damage_info or not damage_info.result or damage_info.result.type ~= "death" then
        return
    end

    local player_unit = managers.player:player_unit()
    if not player_unit or damage_info.attacker_unit ~= player_unit then
        return
    end
    local is_civilian = managers.enemy and managers.enemy.is_civilian
        and managers.enemy:is_civilian(self._unit)
    if is_civilian then
        return
    end

    local kills_required = managers.player:upgrade_value("team", "crew_throwable_regen", 0)
    if kills_required <= 0 then
        return
    end

    local kills = (managers.player._throw_regen_kills or 0) + 1
    if kills >= kills_required then
        managers.player:add_grenade_amount(1, true)
        managers.player._throw_regen_kills = 0
    else
        managers.player._throw_regen_kills = kills
    end
end)
