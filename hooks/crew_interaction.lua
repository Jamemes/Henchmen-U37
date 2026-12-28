-- Crew Quick: reduce ordinary interaction timers. Pager timers remain unchanged.
local _old_interaction_timer = BaseInteractionExt._get_timer
function BaseInteractionExt:_get_timer(...)
    -- Respect custom timers supplied by interaction subclasses exactly as the
    -- modern implementation does; Quick only multiplies the normal timer.
    if self:_get_modified_timer() then
        return _old_interaction_timer(self, ...)
    end
    local timer = _old_interaction_timer(self, ...)
    if timer and self.tweak_data ~= "corpse_alarm_pager" then
        timer = timer * managers.player:crew_ability_upgrade_value("crew_interact", 1)
    end
    return timer
end
