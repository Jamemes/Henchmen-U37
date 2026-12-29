-- U37 CopActionShoot chooses auto/single from the NPC template's .auto
-- field. For customized Team AI keep the original usage table/targeting
-- behavior; select the actual player weapon's historical firing mode instead.
local old_update = CopActionShoot.update
function CopActionShoot:update(t, ...)
    local weapon = self._weapon_base
    if not weapon or not weapon._hu37_use_player_stats or not weapon.hu37_crafted_fire_mode then
        return old_update(self, t, ...)
    end
    local automatic = weapon:hu37_crafted_fire_mode() == "auto"
    self._automatic_weap = automatic
    -- Weapon dispersion belongs to the crafted player gun. Retain AI aiming
    -- and target prediction but suppress the extra NPC template spread.
    self._spread = 0
    if not automatic and self._autofiring then
        weapon:stop_autofire()
        self._autofiring = nil
        self._autoshots_fired = nil
    end
    local last = weapon._hu37_last_shot_time
    local result = old_update(self, t, ...)
    if not automatic and weapon._hu37_last_shot_time ~= last then
        -- Preserve the native aim/LOS decisions, but the recovery interval
        -- after a successful single shot must match the player's weapon.
        self._shoot_t = t + weapon:hu37_crafted_fire_interval()
    end
    return result
end
