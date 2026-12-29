-- Per-bot skill upgrades. Every unit acquires crew_active and its selected
-- passive skill; replacing/despawning that bot releases the exact same set.

local function _crew_skill_definition(skill_id)
    if not skill_id or skill_id == "" then
        return nil
    end

    local definitions = tweak_data.upgrades and tweak_data.upgrades.crew_skill_definitions
    return definitions and definitions[skill_id]
end

local function _upgrade_list(item_id)
    if not item_id or item_id == "" then
        return nil
    end

    local upgrades = tweak_data.upgrades
    local definition = upgrades.crew_skill_definitions and upgrades.crew_skill_definitions[item_id]
        or upgrades.crew_ability_definitions and upgrades.crew_ability_definitions[item_id]
    if definition and type(definition.upgrades) == "table" then
        return definition.upgrades
    end

    -- Crew abilities without an explicit passive list use their own team upgrade key.
    if upgrades.crew_ability_definitions and upgrades.crew_ability_definitions[item_id] then
        return {{category = "team", upgrade = item_id}}
    end

    return nil
end

local function _acquire_item(item_id)
    local upgrades = _upgrade_list(item_id)
    for _, upgrade in ipairs(upgrades or {}) do
        managers.player:aquire_incremental_upgrade({
            category = upgrade.category,
            upgrade = upgrade.upgrade
        })
    end
end

local function _release_item(item_id)
    local upgrades = _upgrade_list(item_id)
    for _, upgrade in ipairs(upgrades or {}) do
        managers.player:unaquire_incremental_upgrade({
            category = upgrade.category,
            upgrade = upgrade.upgrade
        })
    end
end

function TeamAIBase:set_henchman_loadout(loadout)
    self:remove_henchman_upgrades()

    loadout = type(loadout) == "table" and deep_clone(loadout) or {}
    self._hu37_loadout = loadout

    managers.player:aquire_incremental_upgrade({category = "team", upgrade = "crew_active"})
    _acquire_item(loadout.skill)
    _acquire_item(loadout.ability)

    -- AP ammunition affects all currently equipped AI weapons, not just the
    -- unit whose profile was changed. The native AI inventory remains in charge
    -- of applying it to weapons created afterwards.
    if managers.player.crew_ai_ap_ammo then
        managers.player:crew_ai_ap_ammo()
    end
    if managers.player.crew_ai_cable_ties then
        managers.player:crew_ai_cable_ties()
    end
end

function TeamAIBase:remove_henchman_upgrades()
    local loadout = self._hu37_loadout
    if not loadout then
        return
    end

    _release_item(loadout.ability)
    _release_item(loadout.skill)
    managers.player:unaquire_incremental_upgrade({category = "team", upgrade = "crew_active"})
    self._hu37_loadout = nil
    if managers.player and managers.player.crew_ai_ap_ammo then
        managers.player:crew_ai_ap_ammo()
    end
end

local _hu37_old_team_ai_pre_destroy = TeamAIBase.pre_destroy
function TeamAIBase:pre_destroy(unit)
    self:remove_henchman_upgrades()
    if HenchmenU37 and HenchmenU37.clear_armor_variant_cache then
        HenchmenU37.clear_armor_variant_cache(unit or self._unit)
    end
    return _hu37_old_team_ai_pre_destroy(self, unit)
end
