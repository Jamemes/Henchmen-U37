-- Counter-Tase backport for Update 37.1 TeamAIDamage.
-- Keep native damage calculation and recovery; armor changes the interval
-- between ordinary bullet hits, not the health pool or damage amount.

-- Select the interval at damage time: armor is assigned after the native
-- TeamAIDamage constructor, and the visual armor sequence can be unavailable.
-- Keep any native/modded base interval and add only the selected armor bonus.
local default_armor_intervals = {0, 0.04, 0.08, 0.12, 0.18, 0.25, 0.35}
local default_stagger_resistance = {0, 0.15, 0.30, 0.45, 0.60, 0.80, 1}
local hurt_ranks = {light_hurt = 1, hurt = 2, heavy_hurt = 3, expl_hurt = 3}
local rank_to_hurt = {[0] = "dmg_rcv", "light_hurt", "hurt", "heavy_hurt"}

local function armor_level(damage)
    local unit = damage._unit
    local base = alive(unit) and unit.base and unit:base()
    local id = base and (base._hu37_armor_variant or base._hu37_loadout and base._hu37_loadout.armor_variant)
    local armors = tweak_data and tweak_data.blackmarket and tweak_data.blackmarket.armors or {}
    local armor = id and armors[id]
    return armor and armor.upgrade_level or 1
end

function TeamAIDamage:_hu37_refresh_armor_damage_interval()
    local native = self._hu37_native_dmg_interval
    if native == nil then
        native = type(self._dmg_interval) == "number" and self._dmg_interval or 0
        self._hu37_native_dmg_interval = native
    end
    local level = armor_level(self)
    local intervals = tweak_data and tweak_data.upgrades and tweak_data.upgrades.henchman_armor_damage_interval or default_armor_intervals
    local bonus = intervals[level] or 0
    if type(bonus) ~= "number" or bonus < 0 then bonus = 0 end
    local previous = self._dmg_interval
    self._hu37_armor_damage_bonus = bonus
    self._dmg_interval = native + bonus
    -- If equipment changes mid-session, the new armor applies to the
    -- existing cooldown rather than retaining the old armor's window.
    if previous ~= self._dmg_interval and type(self._last_received_dmg_t) == "number" then
        self._next_allowed_dmg_t = self._last_received_dmg_t + self._dmg_interval
    end
    return bonus
end

if not TeamAIDamage._hu37_armor_interval_patched then
    TeamAIDamage._hu37_armor_interval_patched = true

    -- This is the type selected by TeamAIDamage:_apply_damage after health
    -- subtraction. Native "dmg_rcv" represents a hit without a hurt action;
    -- light_hurt only affects the upper body. Preserve all other result
    -- types (e.g. death, bleedout, fatal, stun and special reactions).
    local native_damage_type = TeamAIDamage.get_damage_type
    if native_damage_type then
        function TeamAIDamage:get_damage_type(...)
            local hurt = native_damage_type(self, ...)
            local rank = hurt_ranks[hurt]
            if not rank then return hurt end
            local resistances = tweak_data and tweak_data.upgrades
                and tweak_data.upgrades.henchman_armor_stagger_resistance or default_stagger_resistance
            local resistance = resistances[armor_level(self)] or 0
            if type(resistance) ~= "number" or resistance <= 0 then return hurt end
            if resistance >= 1 then return "dmg_rcv" end
            -- Fractional rank reduction makes both frequency and severity
            -- steadily decrease; use one random sample for a fractional rank.
            local scaled = rank * (1 - resistance)
            local reduced = math.floor(scaled)
            if scaled > reduced and math.random() < scaled - reduced then
                reduced = reduced + 1
            end
            if reduced >= rank then return hurt end
            return rank_to_hurt[reduced]
        end
    end

    local native_bullet = TeamAIDamage.damage_bullet
    if native_bullet then
        function TeamAIDamage:damage_bullet(...)
            self:_hu37_refresh_armor_damage_interval()
            -- The native PlayerDamage._chk_dmg_too_soon permits a larger hit
            -- even during the cooldown. Preserve that behavior and callbacks.
            return native_bullet(self, ...)
        end
    end

    local native_melee = TeamAIDamage.damage_melee
    if native_melee then
        function TeamAIDamage:damage_melee(...)
            self:_hu37_refresh_armor_damage_interval()
            -- Native melee still lands immediately, but it also starts the
            -- ordinary bullet cooldown, as it did in U37.
            return native_melee(self, ...)
        end
    end

    -- U37's host sync_damage_bullet path bypasses the normal interval and
    -- doesn't record last damage. Apply the same interval for host-received
    -- bullet reports (the RPC damage value is in health granularity units).
    -- HuskTeamAIDamage overrides its own sync method; do not alter it.
    local native_sync = TeamAIDamage.sync_damage_bullet
    local native_apply = TeamAIDamage._apply_damage
    if native_sync and native_apply then
        function TeamAIDamage:_apply_damage(attack_data, result, ...)
            local sync_armor_bullet = self._hu37_sync_armor_bullet
            -- Consume the context before native callbacks to avoid recording
            -- another damage event triggered recursively by a listener.
            if sync_armor_bullet then self._hu37_sync_armor_bullet = nil end
            local damage_percent, health_subtracted = native_apply(self, attack_data, result, ...)
            if sync_armor_bullet and result.variant == "bullet" then
                local t = TimerManager:game():time()
                self._last_received_dmg_t = t
                self._last_received_dmg = health_subtracted
                self._next_allowed_dmg_t = t + self._dmg_interval
            end
            return damage_percent, health_subtracted
        end

        function TeamAIDamage:sync_damage_bullet(attacker, damage, ...)
            local bonus = self:_hu37_refresh_armor_damage_interval()
            if bonus <= 0 or type(damage) ~= "number" or type(self._HEALTH_TOTAL_PERCENT) ~= "number" then
                return native_sync(self, attacker, damage, ...)
            end
            if not self:_cannot_take_damage()
                and PlayerDamage._chk_dmg_too_soon(self, damage * self._HEALTH_TOTAL_PERCENT) then
                return
            end
            local old = self._hu37_sync_armor_bullet
            self._hu37_sync_armor_bullet = true
            local result = native_sync(self, attacker, damage, ...)
            self._hu37_sync_armor_bullet = old
            return result
        end
    end
end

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
