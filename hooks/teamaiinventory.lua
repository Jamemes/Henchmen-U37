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
        hit_slotmask = managers.slot:get_mask(Network:is_server() and "bullet_impact_targets" or "bullet_impact_targets_no_AI"),
        hit_player = Network:is_server(),
        user_sound_variant = tweak_data.character[self._unit:base()._tweak_table].weapon_voice,
        alert_AI = Network:is_server(),
        alert_filter = self._unit:brain().SO_access and self._unit:brain():SO_access() or nil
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

-- Reverting a crafted slot must restore the character's real native NPC
-- weapon, not leave the previous custom gun equipped.
function TeamAIInventory:restore_henchman_default_weapon(slot, equip)
    local index=slot=="primary" and 2 or slot=="secondary" and 1 or tonumber(slot)
    if index~=1 and index~=2 then return false end
    local choice=index==2 and "primary" or "secondary"
    local base=self._unit:base()
    local td=tweak_data.character[base._tweak_table]
    local default=td and td.weapon and td.weapon.weapons_of_choice and td.weapon.weapons_of_choice[choice]
    local old=self._available_selections and self._available_selections[index]
    local old_unit=old and old.unit
    if default then
        if alive(old_unit) and old_unit:name()==default and not old_unit:base()._hu37_use_player_stats then
            if equip and self:equipped_selection()~=index then self:equip_selection(index,true) end
            return true
        end
        self:add_unit_by_name(default,equip or self:equipped_selection()==index)
        return true
    end
    if alive(old_unit) then
        local was_equipped=self:equipped_selection()==index
        self:remove_selection(index,true)
        if alive(old_unit) then old_unit:set_slot(0); World:delete_unit(old_unit) end
        if was_equipped and self:is_selection_available(index==2 and 1 or 2) then self:equip_selection(index==2 and 1 or 2,true) end
        self:_call_listeners("unequip")
    end
    return true
end

-- U37's native preload accepts a level table, but its mask visibility path
-- checks readiness before resolving that table. Resolve once, use the same
-- Idstring for load/readiness, and ignore obsolete async callbacks.
local function _hu37_ai_mask_data(self)
    local name=managers.criminals:character_name_by_unit(self._unit)
    local data=name and managers.criminals:character_data_by_name(name)
    if not data then return nil,nil,nil end
    local path=data.mask_obj
    if type(path)=="table" then
        local level=Global.level_data and Global.level_data.level_id
        path=level and path[level] or path.default
    end
    return path,data,name
end
local native_unload_mask=TeamAIInventory._unload_mask
function TeamAIInventory:_unload_mask()
    self._hu37_mask_generation=(self._hu37_mask_generation or 0)+1
    self._mask_unit_loaded=false
    return native_unload_mask(self)
end
function TeamAIInventory:preload_mask()
    local path=_hu37_ai_mask_data(self)
    if not path then return end
    if self._mask_unit_name==path then
        if self._mask_unit_loaded then self:_reset_mask_visibility() end
        return
    end
    if self._mask_unit_name then self:_unload_mask() end
    self._hu37_mask_generation=(self._hu37_mask_generation or 0)+1
    local generation=self._hu37_mask_generation
    self._mask_unit_name=path
    self._mask_unit_loaded=false
    managers.dyn_resource:load(Idstring("unit"),Idstring(path),DynamicResourceManager.DYN_RESOURCES_PACKAGE,function(status)
        if generation~=self._hu37_mask_generation or not alive(self._unit) then return end
        self._mask_unit_loaded=status and true or false
        if self._mask_unit_loaded then self:_reset_mask_visibility() end
    end)
end

function TeamAIInventory:set_mask_visibility(state)
    self._mask_visibility=state
    if not state then
        if alive(self._mask_unit) then
            for _,child in ipairs(self._mask_unit:children()) do child:unlink(); World:delete_unit(child) end
            self._mask_unit:unlink()
            World:delete_unit(self._mask_unit)
        end
        self._mask_unit=nil
        return
    end
    if not alive(self._unit) or alive(self._mask_unit) then return end
    local path,data,name=_hu37_ai_mask_data(self)
    if not path then return end
    if self._mask_unit_name~=path then self:preload_mask(); return end
    if not self._mask_unit_loaded and not managers.dyn_resource:is_resource_ready(Idstring("unit"),Idstring(path),DynamicResourceManager.DYN_RESOURCES_PACKAGE) then return end
    local align=self._unit:get_object(Idstring("Head"))
    if not align then return end
    local mask=World:spawn_unit(Idstring(path),align:position(),align:rotation())
    if not alive(mask) then return end
    local base=mask:base()
    if base and base.apply_blueprint and type(data.mask_blueprint)=="table" then base:apply_blueprint(data.mask_blueprint) end
    self._unit:link(align:name(),mask,mask:orientation_object():name())
    self._mask_unit=mask
    local mask_data=data.mask_id and tweak_data.blackmarket.masks[data.mask_id]
    if not mask_data or not mask_data.type then
        local backside=World:spawn_unit(Idstring("units/payday2/masks/msk_backside/msk_backside"),align:position(),align:rotation())
        if alive(backside) then mask:link(mask:orientation_object():name(),backside,backside:orientation_object():name()) end
    end
    if not mask_data or not mask_data.skip_mask_on_sequence then
        local sequence=managers.blackmarket:character_mask_on_sequence_by_character_name(name)
        if sequence and self._unit:damage():has_sequence(sequence) then self._unit:damage():run_sequence_simple(sequence) end
    end
end

-- Install on either class hook entrypoint: BLT hook ordering may differ
-- depending on which required script loads the native husk inventory first.
HenchmenU37=HenchmenU37 or {}
function HenchmenU37.install_husk_team_ai_inventory()
    if not HuskTeamAIInventory or not TeamAIInventory then return end
    for _,method in ipairs({"preload_mask","_unload_mask","set_mask_visibility","restore_henchman_default_weapon",
        "add_unit_by_factory_blueprint","add_unit_by_factory_name"}) do
        if TeamAIInventory[method] then HuskTeamAIInventory[method]=TeamAIInventory[method] end
    end
end
HenchmenU37.install_husk_team_ai_inventory()
