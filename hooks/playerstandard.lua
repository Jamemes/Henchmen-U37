local _hu37_old_swap_speed = PlayerStandard._get_swap_speed_multiplier
function PlayerStandard:_get_swap_speed_multiplier(...)
    return _hu37_old_swap_speed(self, ...) * managers.player:upgrade_value("team", "crew_faster_swap", 1)
end
