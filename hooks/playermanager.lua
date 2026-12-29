-- Runtime consumers for passive crew skills. These are deliberately applied
-- through Update 37.1's existing stat functions instead of changing AI weapon
-- damage or hard-coding player stats in the menu.

-- Update 37.1's max_health does not call this helper yet. Define the same
-- additive API used by later versions for compatibility with other consumers.
function PlayerManager:health_skill_addend()
    return self:thick_skin_value() + self:upgrade_value("team", "crew_add_health", 0)
end

local _old_max_health = PlayerManager.max_health
function PlayerManager:max_health(...)
    local health = _old_max_health(self, ...)
    return health + self:upgrade_value("team", "crew_add_health", 0) * self:health_skill_multiplier()
end

local _old_body_armor_skill_addend = PlayerManager.body_armor_skill_addend
function PlayerManager:body_armor_skill_addend(...)
    return _old_body_armor_skill_addend(self, ...) + self:upgrade_value("team", "crew_add_armor", 0)
end

local _old_skill_dodge_chance = PlayerManager.skill_dodge_chance
function PlayerManager:skill_dodge_chance(...)
    return _old_skill_dodge_chance(self, ...) + self:upgrade_value("team", "crew_add_dodge", 0)
end

function PlayerManager:mod_movement_penalty(movement_penalty, ...)
    local skill_mods = self:upgrade_value("player", "passive_armor_movement_penalty_multiplier", 1)
    skill_mods = skill_mods * self:upgrade_value("team", "crew_reduce_speed_penalty", 1)
    if skill_mods < 1 and movement_penalty < 1 then
        movement_penalty = 1 - (1 - movement_penalty) * skill_mods
    end
    return movement_penalty
end

function PlayerManager:stamina_addend()
    return self:upgrade_value("team", "crew_add_stamina", 0)
end

function PlayerManager:crew_ai_ap_ammo()
    local all_ai = managers.groupai and managers.groupai:state():all_AI_criminals() or {}
    for _, data in pairs(all_ai) do
        if not data.is_deployable and alive(data.unit) then
            local inventory = data.unit:inventory()
            if inventory and inventory.update_ap_ammo then
                inventory:update_ap_ammo()
            end
        end
    end
end



-- Shared ability helpers. The active crew count selects the appropriate tier
-- of the ability's value table, matching the modern crew system.
function PlayerManager:crew_ability_upgrade_value(upgrade, default)
    local level = self._global and self._global.upgrades and self._global.upgrades.team
        and self._global.upgrades.team[upgrade]
    local values = tweak_data.upgrades and tweak_data.upgrades.values
        and tweak_data.upgrades.values.team and tweak_data.upgrades.values.team[upgrade]
    if not level or not values then
        return default or 0
    end

    local active = self:upgrade_value("team", "crew_active", 0)
    local value = values[level]
    if type(value) == "table" then
        return value[active] ~= nil and value[active] or (default or 0)
    end
    return value ~= nil and value or (default or 0)
end

function PlayerManager:start_custom_cooldown(category, upgrade, cooldown)
    self._hu37_custom_cooldowns = self._hu37_custom_cooldowns or {}
    local key = tostring(category) .. "_" .. tostring(upgrade)
    self._hu37_custom_cooldowns[key] = TimerManager:game():time() + math.max(0, cooldown or 0)
end

function PlayerManager:is_custom_cooldown_not_active(category, upgrade)
    local key = tostring(category) .. "_" .. tostring(upgrade)
    local end_time = self._hu37_custom_cooldowns and self._hu37_custom_cooldowns[key]
    return not end_time or TimerManager:game():time() >= end_time
end

function PlayerManager:crew_ai_cable_ties()
    if self._hu37_cable_ties_granted or self._hu37_cable_ties_callback_queued then
        return
    end
    self._hu37_cable_ties_callback_queued = true
    managers.enemy:add_delayed_clbk(
        "HenchmenU37_CrewCableTies",
        callback(self, self, "_hu37_grant_crew_cable_ties"),
        TimerManager:game():time() + 1
    )
end

function PlayerManager:_hu37_grant_crew_cable_ties()
    self._hu37_cable_ties_callback_queued = nil
    local amount = self:crew_ability_upgrade_value("crew_ai_cable_ties", 0)
    if amount > 0 and not self._hu37_cable_ties_granted then
        self:add_cable_ties(amount)
        self._hu37_cable_ties_granted = true
    end
end

function PlayerManager:add_cable_ties(amount)
    local name = "cable_tie"
    local equipment = tweak_data.equipments.specials[name]
    local special = self._equipment.specials[name]
    local extra = self:_equipped_upgrade_value(equipment) + self:upgrade_value(name, "quantity")
    -- The modern game raised the cable-tie cap to ten; Update 37.1 only
    -- defines the starting quantity, so provide the same cap for this ability.
    local max_amount = equipment.max_quantity or math.max(10, equipment.quantity + extra)
    local new_amount

    if special then
        local current = Application:digest_value(special.amount, false)
        new_amount = math.min(current + amount, max_amount)
        special.amount = Application:digest_value(new_amount, true)
        managers.hud:set_cable_ties_amount(HUDManager.PLAYER_PANEL, new_amount)
    else
        new_amount = math.min(amount, max_amount)
        self._equipment.specials[name] = {
            is_cable_tie = true,
            amount = Application:digest_value(new_amount, true)
        }
        managers.hud:set_cable_tie(HUDManager.PLAYER_PANEL, {
            icon = equipment.icon,
            amount = new_amount
        })
    end

    self:update_synced_cable_ties_to_peers(new_amount)
end

