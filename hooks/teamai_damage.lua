-- Counter-Tase backport for Update 37.1 TeamAIDamage.
-- Keep all normal damage/recovery behavior in the native class and add only
-- the missing ability callbacks.

function TeamAIDamage:give_shock_to_taser_no_damage()
    local taser_unit = self._taser_unit
    local char_damage = alive(taser_unit) and taser_unit:character_damage()
    if not char_damage or not char_damage.force_hurt or char_damage:dead() then
        return
    end

    self._countering_tase = true
    local head_pos = mvector3.copy(taser_unit:movement():m_head_pos())
    local damage_info = {
        damage = 0,
        variant = "counter_tased",
        pos = head_pos,
        attack_dir = -taser_unit:movement()._action_common_data.fwd,
        col_ray = {
            unit = taser_unit,
            position = head_pos
        },
        result = {
            type = "counter_tased",
            variant = "counter_tased"
        }
    }

    char_damage:force_hurt(damage_info)
    local sound = taser_unit:sound()
    if sound then
        sound:play("tase_counter_attack", nil, true)
    end
end

local _hu37_old_damage_tase = TeamAIDamage.damage_tase
function TeamAIDamage:damage_tase(attack_data, ...)
    self._countering_tase = nil
    self._taser_unit = nil

    -- The modern Team AI implementation rejects tase while already down.
    -- Update 37.1's native method lacks this guard, so apply it before forwarding.
    if self._bleed_out then
        return
    end

    local result = _hu37_old_damage_tase(self, ...)
    if not result then
        return result
    end

    self._taser_unit = attack_data and attack_data.attacker_unit or nil
    if result and Network:is_server() and self._taser_unit
        and managers.player:has_category_upgrade("team", "crew_ai_counter_tase")
        and managers.player:is_custom_cooldown_not_active("team", "crew_ai_counter_tase")
        and not self._to_counter_tase_clbk_id then
        self._to_counter_tase_clbk_id = "TeamAIDamage_to_counter_tase" .. tostring(self._unit:key())
        managers.enemy:add_delayed_clbk(
            self._to_counter_tase_clbk_id,
            callback(self, self, "clbk_to_counter_tase"),
            TimerManager:game():time() + self._char_dmg_tweak.TASED_TIME * 0.1
        )
    end
    return result
end

function TeamAIDamage:clbk_to_counter_tase()
    self:give_shock_to_taser_no_damage()
    if self._countering_tase then
        local cooldown = managers.player:crew_ability_upgrade_value("crew_ai_counter_tase", 180)
        managers.player:start_custom_cooldown("team", "crew_ai_counter_tase", cooldown)
        self._to_incapacitated_prevent = true
    end
    self._to_counter_tase_clbk_id = nil
end

local _hu37_old_exit_to_incapacitated = TeamAIDamage.clbk_exit_to_incapacitated
function TeamAIDamage:clbk_exit_to_incapacitated(...)
    if self._to_incapacitated_prevent then
        self._to_incapacitated_prevent = nil
        -- Leave _to_incapacitated_clbk_id set: the native recovery method uses
        -- it as the signal that this bot was still in its tase transition.
        self:on_tase_ended()
        return
    end
    return _hu37_old_exit_to_incapacitated(self, ...)
end

local _hu37_old_on_tase_ended = TeamAIDamage.on_tase_ended
function TeamAIDamage:on_tase_ended(...)
    local result = _hu37_old_on_tase_ended(self, ...)
    self._taser_unit = nil
    self._countering_tase = nil
    self._to_incapacitated_prevent = nil
    return result
end

local _hu37_old_clear_callbacks = TeamAIDamage._clear_damage_transition_callbacks
function TeamAIDamage:_clear_damage_transition_callbacks(...)
    if self._to_counter_tase_clbk_id then
        managers.enemy:remove_delayed_clbk(self._to_counter_tase_clbk_id)
        self._to_counter_tase_clbk_id = nil
    end
    self._taser_unit = nil
    self._countering_tase = nil
    self._to_incapacitated_prevent = nil
    return _hu37_old_clear_callbacks(self, ...)
end

-- Update 37.1 does not have CopDamage:force_hurt, which the counter-tase
-- animation path uses to deliver a zero-damage melee reaction to the taser.
function CopDamage:force_hurt(attack_data)
    if self._dead then
        return
    end
    attack_data.damage = attack_data.damage or 0
    attack_data.result = attack_data.result or {
        type = attack_data.type,
        variant = attack_data.variant
    }
    self:_call_listeners(attack_data)
end
