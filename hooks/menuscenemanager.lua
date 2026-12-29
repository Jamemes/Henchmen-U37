-- Update 37.1 port of the three-character Henchmen preview stage.
-- Character and weapon resources are loaded by the vanilla MenuSceneManager.

HenchmenU37 = HenchmenU37 or {}

local function _hu37_character_entry(workname)
    if not workname then
        return nil, nil
    end

    local converted = CriminalsManager.convert_old_to_new_character_workname(workname)
    for _, entry in ipairs(tweak_data.criminals.characters or {}) do
        if entry.name == workname or entry.name == converted then
            local ai_id = entry.static_data and entry.static_data.ai_character_id
            return entry, ai_id and tweak_data.blackmarket.characters[ai_id]
        end
    end

    return nil, nil
end

local function _hu37_blueprint(factory_id, blueprint_string)
    if not factory_id or type(blueprint_string) ~= "string" or blueprint_string == "" then
        return nil
    end

    local ok, blueprint = pcall(function()
        return managers.weapon_factory:unpack_blueprint_from_string(factory_id, blueprint_string)
    end)

    return ok and type(blueprint) == "table" and blueprint or nil
end

local function _hu37_clear_preview_weapons(scene, unit)
    if not alive(unit) then
        return
    end

    local key = unit:key()
    if scene._hu37_pending_texture_switches then
        scene._hu37_pending_texture_switches[key] = nil
    end
    local weapon_data = scene._weapon_units and scene._weapon_units[key]
    if weapon_data then
        for _, slot in ipairs({"primary", "secondary"}) do
            local old = weapon_data[slot]
            if old then
                if alive(old.unit) then
                    old.unit:unlink()
                    old.unit:set_slot(0)
                    World:delete_unit(old.unit)
                end
                if old.name then
                    managers.dyn_resource:unload(Idstring("unit"), old.name, DynamicResourceManager.DYN_RESOURCES_PACKAGE, false)
                end
            end
        end
        scene._weapon_units[key] = nil
    end
end

local function _hu37_delete_character(scene, unit)
    if not alive(unit) then
        return
    end

    scene:_delete_character_mask(unit)
    _hu37_clear_preview_weapons(scene, unit)
    if HenchmenU37.clear_armor_variant_cache then
        HenchmenU37.clear_armor_variant_cache(unit)
    end
    World:delete_unit(unit)
end

Hooks:PostHook(MenuSceneManager, "_set_up_templates", "HenchmenU37_AddSceneTemplate", function(self)
    local source = self._scene_templates.blackmarket_item or self._scene_templates.standard
    if not source then
        return
    end

    local ref = self._bg_unit:get_object(Idstring("a_camera_reference"))
    local character_ref = self._bg_unit:get_object(Idstring("a_reference"))
    local target = Vector3(0, 0, ref:position().z)
    local offset = Vector3(ref:position().x, ref:position().y, 0)

    self._scene_templates.crew_management = {
        use_character_grab = false,
        camera_pos = offset:rotate_with(Rotation(90)),
        target_pos = target,
        character_pos = character_ref:position() + Vector3(0, 500, 0),
        fov = 40,
        lights = {
            self:_create_light({
                far_range = 300,
                color = Vector3(0.86, 0.57, 0.31) * 3,
                position = Vector3(56, 100, -10)
            }),
            self:_create_light({
                far_range = 3000,
                specular_multiplier = 6,
                color = Vector3(1, 2.5, 4.5) * 3,
                position = Vector3(-1000, -300, 800)
            }),
            self:_create_light({
                far_range = 800,
                specular_multiplier = 0,
                color = Vector3(1, 1, 1) * 0.35,
                position = Vector3(300, 100, 0)
            })
        }
    }
end)

function MenuSceneManager:_hu37_setup_henchmen_characters()
    self._hu37_henchmen_characters = self._hu37_henchmen_characters or {}
    local dummy_data = tweak_data.blackmarket.characters.locked
    local unit_name = dummy_data and dummy_data.menu_unit

    if not unit_name then
        Application:error("[HenchmenU37] Could not find the Update 37.1 menu character unit")
        return
    end

    for index = 1, 3 do
        local old_unit = self._hu37_henchmen_characters[index]
        if alive(old_unit) then
            _hu37_delete_character(self, old_unit)
        end

        local pos, rot = self:get_henchmen_positioning(index)
        local unit = World:spawn_unit(Idstring(unit_name), pos, rot)
        if alive(unit) then
            self:_init_character(unit, index)
            self._hu37_henchmen_characters[index] = unit
            self._character_visibilities[unit:key()] = false
            self:_chk_character_visibility(unit)
        end
    end
end

function MenuSceneManager:get_henchmen_positioning(index)
    local offset = Vector3(0, -200, -130)
    local rotations = {-65, -79, -89}
    local pos = Vector3()
    local rot = Rotation()
    local look = Vector3()

    mrotation.set_yaw_pitch_roll(rot, rotations[index] or -79, 0, 0)
    mvector3.set(pos, offset)
    mvector3.rotate_with(pos, rot)
    mvector3.set(look, pos)
    mvector3.negate(look)
    mvector3.set_z(look, 0)
    mvector3.set(look, look + Vector3(100, 150, 0))
    mrotation.set_look_at(rot, look, math.UP)
    mvector3.set_x(pos, 50 - 80 * index)
    mvector3.set_z(pos, -135)

    return pos, rot
end

function MenuSceneManager:_hu37_set_preview_character(index, workname, character_entry, character_data)
    local unit = self._hu37_henchmen_characters and self._hu37_henchmen_characters[index]
    if not alive(unit) then
        return nil
    end

    -- Update 37.1 has one proper menu mannequin with material sequences for
    -- the four crew identities. Its AI `npc_unit` assets are not menu mannequins
    -- and do not guarantee the idle_menu animation state.
    local desired_unit = tweak_data.blackmarket.characters.locked.menu_unit

    if unit:name() ~= Idstring(desired_unit) then
        local pos, rot = unit:position(), unit:rotation()
        _hu37_delete_character(self, unit)
        unit = World:spawn_unit(Idstring(desired_unit), pos, rot)
        if not alive(unit) then
            self._hu37_henchmen_characters[index] = nil
            return nil
        end
        self:_init_character(unit, index)
        self._hu37_henchmen_characters[index] = unit
        self._character_visibilities[unit:key()] = true
    end

    self._hu37_henchmen_character_names = self._hu37_henchmen_character_names or {}
    self._hu37_henchmen_character_names[index] = workname

    local converted = workname and CriminalsManager.convert_old_to_new_character_workname(workname)
    local locked_data = converted and tweak_data.blackmarket.characters.locked[converted]
    local sequence = locked_data and locked_data.sequence or character_data and character_data.sequence
    if sequence and unit:damage():has_sequence(sequence) then
        unit:damage():run_sequence_simple(sequence)
    end

    return unit
end

function MenuSceneManager:set_henchmen_profile_preview(index)
    index = math.max(1, math.min(3, tonumber(index) or 1))
    local bm = managers.blackmarket
    local loadout = bm:henchman_loadout(index)
    local workname = bm:preferred_henchmen(index)
    -- Auto-assigned profiles show three distinct representative crew models
    -- in the preview while the actual in-heist character remains auto-picked.
    local preview_workname = workname or ({"russian", "german", "spanish"})[index]
    local entry, character_data = _hu37_character_entry(preview_workname)
    local unit = self:_hu37_set_preview_character(index, preview_workname, entry, character_data)

    if not alive(unit) then
        return false
    end

    self:_delete_character_mask(unit)
    _hu37_clear_preview_weapons(self, unit)

    -- Update 37.1 exposes seven armor geometry sequences on its menu
    -- mannequin; this is an armor-model selector, not a modern player-style.
    HenchmenU37.apply_armor_variant(unit, loadout.armor_variant or "level_1")

    local mask_id = loadout.mask
    local mask_blueprint = loadout.mask_blueprint
    if not mask_id and entry and entry.static_data then
        mask_id = entry.static_data.ai_mask_id
    end
    if not mask_id then
        mask_id = "dallas"
    end

    local mask_data = mask_id and tweak_data.blackmarket.masks[mask_id]
    if mask_data and mask_data.unit then
        if type(mask_blueprint) == "table" then
            self:set_character_mask_by_id(mask_id, mask_blueprint, unit, nil)
        else
            self:set_character_mask(mask_data.unit, unit, nil, mask_id)
        end
    end

    local weapon_id
    local primary_factory = loadout.primary_source_factory_id
    local primary_blueprint = _hu37_blueprint(loadout.primary, loadout.primary_blueprint_string)
    if primary_factory and primary_blueprint and tweak_data.weapon.factory[primary_factory] then
        self:_hu37_set_preview_weapon(unit, primary_factory, primary_blueprint, "primary", loadout.primary_texture_switches)
        weapon_id = loadout.primary_weapon_id
    else
        _hu37_clear_preview_weapons(self, unit)
    end

    local secondary_factory = loadout.secondary_source_factory_id
    local secondary_blueprint = _hu37_blueprint(loadout.secondary, loadout.secondary_blueprint_string)
    if secondary_factory and secondary_blueprint and tweak_data.weapon.factory[secondary_factory] then
        self:_hu37_set_preview_weapon(unit, secondary_factory, secondary_blueprint, "secondary", loadout.secondary_texture_switches)
    else
        -- Missing secondary is intentionally hidden; clear only this slot.
        local weapons = self._weapon_units[unit:key()]
        local old = weapons and weapons.secondary
        if old then
            if alive(old.unit) then
                old.unit:unlink()
                old.unit:set_slot(0)
                World:delete_unit(old.unit)
            end
            if old.name then
                managers.dyn_resource:unload(Idstring("unit"), old.name, DynamicResourceManager.DYN_RESOURCES_PACKAGE, false)
            end
            weapons.secondary = nil
            if not weapons.primary then
                self._weapon_units[unit:key()] = nil
            end
        end
    end

    local category = weapon_id and tweak_data.weapon[weapon_id] and tweak_data.weapon[weapon_id].category
    local pose_list = category and self._global_poses[category] or self._global_poses.generic
    if type(pose_list) == "table" and #pose_list > 0 then
        self:_set_character_unit_pose(pose_list[math.random(#pose_list)], unit)
    else
        self:_set_character_unit_pose("husk_rifle1", unit)
    end

    local pos, rot = self:get_henchmen_positioning(index)
    unit:set_position(pos)
    unit:set_rotation(rot)
    self._character_visibilities[unit:key()] = true
    self:_chk_character_visibility(unit)

    return true
end

function MenuSceneManager:_hu37_set_preview_weapon(unit, factory_id, blueprint, weapon_type, texture_switches)
    self._hu37_pending_texture_switches = self._hu37_pending_texture_switches or {}
    self._hu37_pending_texture_switches[unit:key()] = self._hu37_pending_texture_switches[unit:key()] or {}
    self._hu37_pending_texture_switches[unit:key()][weapon_type] = texture_switches or {}
    self:set_character_equipped_weapon(unit, factory_id, blueprint, weapon_type)
end

local _hu37_old_weapon_unit_loaded = MenuSceneManager.clbk_weapon_base_unit_loaded
function MenuSceneManager:clbk_weapon_base_unit_loaded(params, ...)
    local result = _hu37_old_weapon_unit_loaded(self, params, ...)
    local owner = params and params.owner
    if alive(owner) and self._hu37_pending_texture_switches then
        local by_type = self._hu37_pending_texture_switches[owner:key()]
        local texture_switches = by_type and by_type[params.type]
        if texture_switches ~= nil then
            local weapon_data = self._weapon_units and self._weapon_units[owner:key()]
            local weapon_data_for_type = weapon_data and weapon_data[params.type]
            local weapon_unit = weapon_data_for_type and weapon_data_for_type.unit
            if alive(weapon_unit) and weapon_unit:base() and weapon_unit:base().set_texture_switches then
                local weapon_base = weapon_unit:base()
                weapon_base:set_texture_switches(texture_switches)
                -- A streaming callback may finish assembly before this post-hook
                -- receives control. Apply once more after assigning the switches
                -- so both synchronous and asynchronous resource paths are safe.
                if weapon_base.apply_texture_switches then
                    weapon_base:apply_texture_switches()
                end
            end
            by_type[params.type] = nil
            if not next(by_type) then
                self._hu37_pending_texture_switches[owner:key()] = nil
            end
        end
    end
    return result
end

function MenuSceneManager:update_henchmen_previews()
    for index = 1, 3 do
        self:set_henchmen_profile_preview(index)
    end
end

function MenuSceneManager:enter_henchmen_preview()
    if self._hu37_preview_active then
        return
    end

    self._hu37_preview_active = true
    self._hu37_previous_scene = self._current_scene_template
    self._hu37_restore_visibility = {}

    if alive(self._character_unit) then
        local key = self._character_unit:key()
        self._hu37_restore_visibility[key] = self._character_visibilities[key] ~= false
        self._character_visibilities[key] = false
        self:_chk_character_visibility(self._character_unit)
    end

    for _, unit in ipairs(self._lobby_characters or {}) do
        if alive(unit) then
            local key = unit:key()
            self._hu37_restore_visibility[key] = self._character_visibilities[key] ~= false
            self._character_visibilities[key] = false
            self:_chk_character_visibility(unit)
        end
    end

    self:set_scene_template("crew_management")
    self:update_henchmen_previews()
end

function MenuSceneManager:leave_henchmen_preview()
    if not self._hu37_preview_active then
        return
    end

    self._hu37_preview_active = false
    for index = 1, 3 do
        local unit = self._hu37_henchmen_characters and self._hu37_henchmen_characters[index]
        if alive(unit) then
            self._character_visibilities[unit:key()] = false
            self:_chk_character_visibility(unit)
        end
    end

    local restore_units = {}
    if alive(self._character_unit) then
        table.insert(restore_units, self._character_unit)
    end
    for _, unit in ipairs(self._lobby_characters or {}) do
        if alive(unit) then
            table.insert(restore_units, unit)
        end
    end
    for _, unit in ipairs(restore_units) do
        local key = unit:key()
        local previous = self._hu37_restore_visibility and self._hu37_restore_visibility[key]
        if previous ~= nil then
            self._character_visibilities[key] = previous
            self:_chk_character_visibility(unit)
        end
    end

    local previous_scene = self._hu37_previous_scene
    self._hu37_previous_scene = nil
    self._hu37_restore_visibility = nil
    if previous_scene and previous_scene ~= "crew_management" then
        self:set_scene_template(previous_scene)
    else
        self:set_scene_template("standard")
    end
end

Hooks:PostHook(MenuSceneManager, "init", "HenchmenU37_SetupHenchmenCharacters", function(self)
    self:_hu37_setup_henchmen_characters()
end)


-- API compatibility is attached in the MenuSceneManager hook itself, where
-- Update 37.1's class is guaranteed to exist. This avoids relying on the load
-- order of MenuComponentManager's hook for the original modern GUI methods.
local function _hu37_has_scene_method(name)
    return type(MenuSceneManager) == "table" and type(MenuSceneManager[name]) == "function"
end

if not _hu37_has_scene_method("get_henchmen_character") then
    function MenuSceneManager:get_henchmen_character(index)
        index = math.max(1, math.min(3, tonumber(index) or 1))
        local names = self._hu37_henchmen_character_names
        if type(names) == "table" and names[index] then return names[index] end
        local blackmarket = managers and managers.blackmarket
        if blackmarket and type(blackmarket.preferred_henchmen) == "function" then
            local ok, character = pcall(blackmarket.preferred_henchmen, blackmarket, index)
            if ok and character then return character end
        end
        return ({"russian", "german", "spanish"})[index]
    end
end

if not _hu37_has_scene_method("set_henchmen_loadout") then
    function MenuSceneManager:set_henchmen_loadout(index)
        if type(self.set_henchmen_profile_preview) == "function" then
            return self:set_henchmen_profile_preview(index)
        end
        return false
    end
end

if not _hu37_has_scene_method("set_henchmen_visible") then
    function MenuSceneManager:set_henchmen_visible(visible, index)
        self._character_visibilities = self._character_visibilities or {}
        local function set_one(profile_index)
            local unit = self._hu37_henchmen_characters and self._hu37_henchmen_characters[profile_index]
            if alive(unit) then
                self._character_visibilities[unit:key()] = visible == true
                if type(self._chk_character_visibility) == "function" then
                    self:_chk_character_visibility(unit)
                end
            end
        end
        if index then
            set_one(index)
        else
            for profile_index = 1, 3 do set_one(profile_index) end
        end
    end
end

if not _hu37_has_scene_method("set_henchmen_player_override") then
    function MenuSceneManager:set_henchmen_player_override(index)
        self._henchmen_player_override = index
        self._hu37_player_override = index
    end
end
