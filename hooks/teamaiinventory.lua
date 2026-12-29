-- Add the AP-ammo state used by the modern crew ability. Update 37.1 does
-- not expose the helper, so keep it local to the AI inventory.
function TeamAIInventory:has_ap_ammo()
    return self._hu37_has_ap_ammo and true or false
end

function TeamAIInventory:update_ap_ammo()
    local enabled = managers.player:has_category_upgrade("team", "crew_ai_ap_ammo")
    self._hu37_has_ap_ammo = enabled and true or false

    for _, selection in pairs(self._available_selections or {}) do
        local weapon = alive(selection.unit) and selection.unit:base()
        if weapon and weapon.set_team_ai_ap_rounds then
            weapon:set_team_ai_ap_rounds(self._hu37_has_ap_ammo)
        end
    end
end

local _hu37_old_add_unit = TeamAIInventory.add_unit or CopInventory.add_unit
assert(_hu37_old_add_unit, "HenchmenU37: missing native TeamAIInventory add_unit")
function TeamAIInventory:add_unit(unit, equip, ...)
    local result = _hu37_old_add_unit(self, unit, equip, ...)
    if self.update_ap_ammo then
        self:update_ap_ammo()
    end
    return result
end

-- Update 37.1 TeamAIInventory does not expose the factory/blueprint helpers
-- added by later versions. Backport the NPC factory path while retaining the
-- native TeamAIInventory:add_unit implementation for AP ammo and visibility.
-- Weapon unit assets must be loaded before World:spawn_unit. Calling spawn_unit
-- on an unloaded weapon unit can crash the native engine (access violation).
local HU37_IDS_UNIT = Idstring("unit")

function TeamAIInventory:add_unit_by_factory_blueprint(factory_id, equip, instant, blueprint, texture_switches, cosmetics, weapon_id, selection_index)
    local factory_weapon = tweak_data.weapon.factory[factory_id]
    if not factory_weapon or not factory_weapon.unit then
        Application:error("[HenchmenU37] Unknown weapon factory", tostring(factory_id))
        return nil
    end

    local ids_unit_name = Idstring(factory_weapon.unit)
    managers.dyn_resource:load(HU37_IDS_UNIT, ids_unit_name, managers.dyn_resource.DYN_RESOURCES_PACKAGE, nil)

    local new_unit = World:spawn_unit(ids_unit_name, Vector3(), Rotation())
    if not alive(new_unit) or not new_unit:base() then
        Application:error("[HenchmenU37] Failed to spawn weapon unit", tostring(factory_id))
        return nil
    end

    local weapon_base = new_unit:base()
    weapon_base:set_factory_data(factory_id)

    -- Keep the NPC _name_id intact. TeamAILogicTravel/Assault read
    -- weapon_tweak_data().usage from it and then resolve char_tweak.weapon
    -- ranges. A player weapon ID has no NPC usage entry and crashes those
    -- logic transitions. Store the selected player weapon ID separately for
    -- the crafted-weapon stat calculations in newnpcraycastweaponbase.lua.
    if type(weapon_id) == "string" and tweak_data.weapon[weapon_id] then
        weapon_base._hu37_weapon_id = weapon_id
        weapon_base._hu37_use_player_stats = true
    end

    if weapon_base.set_texture_switches then
        weapon_base:set_texture_switches(texture_switches)
    end
    if weapon_base.set_cosmetics_data then
        weapon_base:set_cosmetics_data(cosmetics)
    end

    if blueprint and #blueprint > 0 then
        weapon_base:assemble_from_blueprint(factory_id, blueprint)
    else
        weapon_base:assemble(factory_id)
    end
    if weapon_base.check_npc then
        weapon_base:check_npc()
    end

    local ignore_units = {self._unit, new_unit}
    if self._ignore_units then
        for _, ignored_unit in pairs(self._ignore_units) do
            table.insert(ignore_units, ignored_unit)
        end
    end

    local setup_data = {
        user_unit = self._unit,
        ignore_units = ignore_units,
        -- Team AI's native setup does not spend ammunition. The actual clip
        -- size and ammo values still come from the selected weapon tweak data.
        expend_ammo = false,
        autoaim = false,
        hit_slotmask = managers.slot:get_mask("bullet_impact_targets"),
        hit_player = true,
        user_sound_variant = tweak_data.character[self._unit:base()._tweak_table].weapon_voice,
        alert_AI = true,
        alert_filter = self._unit:brain():SO_access()
    }

    weapon_base:setup(setup_data)
    -- The asynchronous assembly callback may have calculated damage before
    -- setup_data contained the Team AI unit. Refresh its state-dependent
    -- multiplier now that the correct shooter is attached.
    if weapon_base._hu37_use_player_stats and weapon_base.update_damage then
        weapon_base:update_damage()
    end
    self:add_unit(new_unit, equip, instant)
    return new_unit
end

function TeamAIInventory:add_unit_by_factory_name(factory_id, equip, instant, blueprint_string, texture_switches, cosmetics_string, weapon_id, selection_index)
    local blueprint
    if blueprint_string and blueprint_string ~= "" then
        local ok, result = pcall(function()
            return managers.weapon_factory:unpack_blueprint_from_string(factory_id, blueprint_string)
        end)
        if ok and type(result) == "table" then
            blueprint = result
        end
    end

    if not blueprint then
        blueprint = managers.weapon_factory:get_default_blueprint_by_factory_id(factory_id)
    end

    local cosmetics
    if cosmetics_string and cosmetics_string ~= "" and managers.blackmarket.cosmetics_from_outfit_string then
        local ok, result = pcall(function()
            return managers.blackmarket:cosmetics_from_outfit_string(cosmetics_string)
        end)
        if ok then
            cosmetics = result
        end
    end

    return self:add_unit_by_factory_blueprint(factory_id, equip, instant, blueprint, texture_switches, cosmetics, weapon_id, selection_index)
end
