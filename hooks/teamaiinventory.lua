-- Add the AP-ammo state used by the modern crew ability. Update 37.1 does
-- not expose the helper, so keep it local to the AI inventory.
if type(TeamAIInventory.has_ap_ammo) ~= "function" then
    function TeamAIInventory:has_ap_ammo()
        return self._hu37_has_ap_ammo and true or false
    end
end

if type(TeamAIInventory.update_ap_ammo) ~= "function" then
    function TeamAIInventory:update_ap_ammo()
        local enabled = false
        if managers.player and type(managers.player.has_category_upgrade) == "function" then
            local ok, result = pcall(managers.player.has_category_upgrade, managers.player, "team", "crew_ai_ap_ammo")
            enabled = ok and result == true
        end
        self._hu37_has_ap_ammo = enabled and true or false

        for _, selection in pairs(self._available_selections or {}) do
            local selected_unit = selection and selection.unit
            local weapon = alive(selected_unit) and selected_unit:base()
            if weapon and type(weapon.set_team_ai_ap_rounds) == "function" then
                pcall(weapon.set_team_ai_ap_rounds, weapon, self._hu37_has_ap_ammo)
            end
        end
    end
end

-- Update 37.1 inherits CopInventory:add_unit and does not set the Team AI
-- visibility/ownership flags added by later TeamAIInventory implementations.
-- Only wrap the inherited method; preserve a native TeamAIInventory override.
if not rawget(TeamAIInventory, "add_unit") then
    local _hu37_old_add_unit = TeamAIInventory.add_unit or CopInventory.add_unit
    assert(_hu37_old_add_unit, "HenchmenU37: missing native TeamAIInventory add_unit")
    function TeamAIInventory:add_unit(unit, equip, ...)
        local result = _hu37_old_add_unit(self, unit, equip, ...)
        if self.update_ap_ammo then
            self:update_ap_ammo()
        end
        if alive(unit) then
            local weapon_base = unit:base()
            if weapon_base and type(weapon_base.set_user_is_team_ai) == "function" then
                pcall(weapon_base.set_user_is_team_ai, weapon_base, true)
            end
            if type(unit.set_enabled) == "function" then
                pcall(unit.set_enabled, unit, false)
            end
            if weapon_base and type(weapon_base.set_visibility_state) == "function" then
                pcall(weapon_base.set_visibility_state, weapon_base, false)
            end
        end
        return result
    end
end

-- Backport the native TeamAIInventory weapon visibility callbacks. Update
-- 37.1 inherits PlayerInventory's equip/set-visibility methods, which do not
-- account for the AI's cool state or refresh the weapon base visibility.
if type(TeamAIInventory._ensure_weapon_visibility) ~= "function" then
    function TeamAIInventory:_ensure_weapon_visibility(override_weapon, override)
        local movement = self._unit and self._unit:movement()
        local show_gun = override or not (movement and type(movement.cool) == "function" and movement:cool())
        local weapon = override_weapon or (type(self.equipped_unit) == "function" and self:equipped_unit())
        if not alive(weapon) then
            return
        end

        if type(weapon.set_enabled) == "function" then
            weapon:set_enabled(show_gun and true or false)
        end
        if type(weapon.set_visible) == "function" then
            weapon:set_visible(show_gun and true or false)
        end
        local weapon_base = weapon:base()
        if weapon_base and type(weapon_base.set_visibility_state) == "function" then
            weapon_base:set_visibility_state(show_gun and true or false)
        end
    end
end

if not rawget(TeamAIInventory, "equip_selection") then
    local _hu37_old_equip_selection = TeamAIInventory.equip_selection
    if type(_hu37_old_equip_selection) == "function" then
        function TeamAIInventory:equip_selection(selection_index, instant, ...)
            local result = _hu37_old_equip_selection(self, selection_index, instant, ...)
            if type(self._ensure_weapon_visibility) == "function" then
                self:_ensure_weapon_visibility()
            end
            return result
        end
    end
end

if not rawget(TeamAIInventory, "set_visibility_state") then
    local _hu37_old_set_visibility_state = TeamAIInventory.set_visibility_state
    if type(_hu37_old_set_visibility_state) == "function" then
        function TeamAIInventory:set_visibility_state(state, ...)
            local movement = self._unit and self._unit:movement()
            if state and movement and type(movement.cool) == "function" and movement:cool() then
                return
            end
            return _hu37_old_set_visibility_state(self, state, ...)
        end
    end
end

-- Update 37.1 TeamAIInventory does not expose the factory/blueprint helpers
-- added by later versions. Backport the NPC factory path while retaining the
-- native TeamAIInventory:add_unit implementation for AP ammo and visibility.
-- Weapon unit assets must be loaded before World:spawn_unit. Calling spawn_unit
-- on an unloaded weapon unit can crash the native engine (access violation).
local HU37_IDS_UNIT = Idstring("unit")

if type(TeamAIInventory.add_unit_by_factory_blueprint) ~= "function" then
function TeamAIInventory:add_unit_by_factory_blueprint(factory_id, equip, instant, blueprint, texture_switches, cosmetics, weapon_id, selection_index)
    local weapon_tweak = tweak_data and tweak_data.weapon
    local factories = weapon_tweak and weapon_tweak.factory
    local factory_weapon = factories and factories[factory_id]
    if type(factory_weapon) ~= "table" or type(factory_weapon.unit) ~= "string" or factory_weapon.unit == "" then
        Application:error("[HenchmenU37] Unknown weapon factory or unit", tostring(factory_id))
        return nil
    end
    if not alive(self._unit) or type(blueprint) ~= "table" then
        Application:error("[HenchmenU37] Invalid Team AI weapon owner or blueprint", tostring(factory_id))
        return nil
    end
    if not managers.dyn_resource or type(managers.dyn_resource.load) ~= "function"
        or not managers.dyn_resource.DYN_RESOURCES_PACKAGE then
        Application:error("[HenchmenU37] Dynamic resource manager is unavailable")
        return nil
    end

    local ids_unit_name = Idstring(factory_weapon.unit)
    local package_name = managers.dyn_resource.DYN_RESOURCES_PACKAGE
    local load_ok, load_error = pcall(managers.dyn_resource.load, managers.dyn_resource,
        HU37_IDS_UNIT, ids_unit_name, package_name, nil)
    if not load_ok then
        Application:error("[HenchmenU37] Could not load weapon resource", tostring(factory_id), tostring(load_error))
        return nil
    end

    -- U37.1's DynamicResourceManager uses a blocking temp-resource load when
    -- no completion callback is supplied (same path as the current Husk AI
    -- inventory). Never call the native spawner unless the resource is ready.
    if type(managers.dyn_resource.is_resource_ready) == "function" then
        local ready_ok, ready = pcall(managers.dyn_resource.is_resource_ready,
            managers.dyn_resource, HU37_IDS_UNIT, ids_unit_name, package_name)
        if not ready_ok or not ready then
            Application:error("[HenchmenU37] Weapon unit resource did not become ready", tostring(factory_id))
            if type(managers.dyn_resource.unload) == "function" then
                pcall(managers.dyn_resource.unload, managers.dyn_resource, HU37_IDS_UNIT, ids_unit_name, package_name, false)
            end
            return nil
        end
    end

    local spawn_ok, new_unit = pcall(World.spawn_unit, World, ids_unit_name, Vector3(), Rotation())
    if not spawn_ok or not alive(new_unit) or not new_unit:base() then
        Application:error("[HenchmenU37] Failed to spawn loaded weapon unit", tostring(factory_id), tostring(new_unit))
        if type(managers.dyn_resource.unload) == "function" then
            pcall(managers.dyn_resource.unload, managers.dyn_resource, HU37_IDS_UNIT, ids_unit_name, package_name, false)
        end
        return nil
    end

    local setup_ok, setup_error = pcall(function()
        local weapon_base = new_unit:base()
        weapon_base:set_factory_data(factory_id)

        -- Keep the NPC _name_id intact. TeamAILogicTravel/Assault read
        -- weapon_tweak_data().usage from it and then resolve char_tweak.weapon
        -- ranges. The chosen player weapon ID is stored separately for the
        -- crafted weapon's firing stats.
        if type(weapon_id) == "string" and tweak_data.weapon[weapon_id] then
            weapon_base._hu37_weapon_id = weapon_id
            weapon_base._hu37_use_player_stats = true
        end

        if type(weapon_base.set_texture_switches) == "function" then
            weapon_base:set_texture_switches(texture_switches)
        end
        if type(weapon_base.set_cosmetics_data) == "function" then
            weapon_base:set_cosmetics_data(cosmetics)
        end

        if #blueprint > 0 then
            weapon_base:assemble_from_blueprint(factory_id, blueprint)
        else
            weapon_base:assemble(factory_id)
        end
        if type(weapon_base.apply_texture_switches) == "function" then
            weapon_base:apply_texture_switches()
        end
        if type(weapon_base.check_npc) == "function" then
            weapon_base:check_npc()
        end

        local ignore_units = {self._unit, new_unit}
        for _, ignored_unit in pairs(self._ignore_units or {}) do
            table.insert(ignore_units, ignored_unit)
        end

        local character_tweak = self._unit:base() and tweak_data.character[self._unit:base()._tweak_table]
        local brain = self._unit:brain()
        local setup_data = {
            user_unit = self._unit,
            ignore_units = ignore_units,
            expend_ammo = false,
            autoaim = false,
            hit_slotmask = managers.slot:get_mask("bullet_impact_targets"),
            hit_player = true,
            user_sound_variant = character_tweak and character_tweak.weapon_voice or "1",
            alert_AI = true,
            alert_filter = brain and type(brain.SO_access) == "function" and brain:SO_access() or nil
        }

        weapon_base:setup(setup_data)
        if weapon_base._hu37_use_player_stats and type(weapon_base.update_damage) == "function" then
            weapon_base:update_damage()
        end

        self:add_unit(new_unit, equip, instant)
    end)

    if not setup_ok then
        Application:error("[HenchmenU37] Could not assemble Team AI weapon", tostring(factory_id), tostring(setup_error))
        if alive(new_unit) then
            pcall(function() new_unit:set_slot(0) end)
            pcall(World.delete_unit, World, new_unit)
        end
        if type(managers.dyn_resource.unload) == "function" then
            pcall(managers.dyn_resource.unload, managers.dyn_resource, HU37_IDS_UNIT, ids_unit_name, package_name, false)
        end
        return nil
    end

    return new_unit
end
end

if type(TeamAIInventory.add_unit_by_factory_name) ~= "function" then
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
        local ok, result = pcall(function()
            return managers.weapon_factory:get_default_blueprint_by_factory_id(factory_id)
        end)
        if ok and type(result) == "table" then
            blueprint = result
        else
            Application:error("[HenchmenU37] Could not resolve default blueprint", tostring(factory_id))
            return nil
        end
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
end
