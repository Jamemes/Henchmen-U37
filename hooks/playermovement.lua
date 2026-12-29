local _hu37_old_max_stamina = PlayerMovement._max_stamina
function PlayerMovement:_max_stamina(...)
    local max_stamina = _hu37_old_max_stamina(self, ...)
    return max_stamina + managers.player:stamina_addend()
end
