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

local function _hu37_signature(value)
    if type(value) ~= "table" then return tostring(value) end
    local fields = {}
    for k, v in pairs(value) do fields[#fields+1] = tostring(k) .. "=" .. _hu37_signature(v) end
    table.sort(fields)
    return "{" .. table.concat(fields, ";") .. "}"
end

local default_factories = {
    russian={primary="wpn_fps_ass_akm",secondary="wpn_fps_pis_beretta"},
    german={primary="wpn_fps_smg_mp5"},
    spanish={primary="wpn_fps_ass_m4",secondary="wpn_fps_smg_mac10"},
    american={primary="wpn_fps_ass_akm",secondary="wpn_fps_pis_1911"}
}
local function _hu37_preview_weapon(loadout, workname, slot)
    local selected=loadout[slot]
    local factory=loadout[slot .. "_source_factory_id"]
    if selected and not factory then factory=selected:gsub("_npc$","") end
    if not selected then
        factory=HenchmenU37.default_weapon_source_factory and HenchmenU37.default_weapon_source_factory(workname,slot)
            or default_factories[workname] and default_factories[workname][slot]
    end
    if not factory or not tweak_data.weapon.factory[factory] then return nil end
    local blueprint=selected and _hu37_blueprint(selected,loadout[slot .. "_blueprint_string"])
    blueprint=blueprint or managers.weapon_factory:get_default_blueprint_by_factory_id(factory)
    if type(blueprint)~="table" then return nil end
    local weapon_id=loadout[slot .. "_weapon_id"] or managers.weapon_factory:get_weapon_id_by_factory_id(factory)
    return factory,blueprint,weapon_id
end

local function _hu37_preview_mask(workname, loadout)
    if HenchmenU37.resolve_mask_unit then
        local path,id=HenchmenU37.resolve_mask_unit(workname,loadout.mask)
        if type(path)=="table" then path=path.default end
        if path then return path,id,id~="character_locked" and loadout.mask_blueprint or nil end
    end
    local masks=tweak_data.blackmarket.masks
    local mask_id=loadout.mask or "character_locked"
    if not masks[mask_id] then mask_id="character_locked" end
    local converted=CriminalsManager.convert_old_to_new_character_workname(workname)
    local data=masks[mask_id]
    local path=mask_id=="character_locked" and (data[converted] or data[workname]) or data.unit
    if type(path)=="table" then path=path.default end
    if not path then return nil end
    return path,mask_id,mask_id~="character_locked" and loadout.mask_blueprint or nil
end

local function _hu37_delete_preview_mask(scene, unit)
    local key=unit:key()
    local old=scene._mask_units[key]
    if not old then return end
    scene._mask_units[key]=nil
    if alive(old.mask_unit) then
        for _,child in ipairs(old.mask_unit:children()) do child:unlink(); World:delete_unit(child) end
        old.mask_unit:unlink()
        World:delete_unit(old.mask_unit)
    end
    managers.dyn_resource:unload(Idstring("unit"),old.mask_name,DynamicResourceManager.DYN_RESOURCES_PACKAGE,false)
end

local function _hu37_delete_character(scene, unit)
    if not alive(unit) then
        return
    end

    local key=unit:key()
    if scene._hu37_preview_by_key then scene._hu37_preview_by_key[key]=nil end
    if scene._hu37_render_cache then scene._hu37_render_cache[key]=nil end
    scene._character_visibilities[key]=nil
    _hu37_delete_preview_mask(scene,unit)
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
    self._hu37_preview_by_key = self._hu37_preview_by_key or {}
    local previous=self._hu37_preview_by_key[unit:key()]
    self._hu37_preview_by_key[unit:key()]=workname
    self._hu37_henchmen_character_names[index] = workname

    local converted = workname and CriminalsManager.convert_old_to_new_character_workname(workname)
    local locked_data = converted and tweak_data.blackmarket.characters.locked[converted]
    local sequence = locked_data and locked_data.sequence or character_data and character_data.sequence
    if previous~=workname and sequence and unit:damage():has_sequence(sequence) then
        unit:damage():run_sequence_simple(sequence)
        if HenchmenU37.clear_armor_variant_cache then HenchmenU37.clear_armor_variant_cache(unit) end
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

    local key=unit:key()
    self._hu37_render_cache=self._hu37_render_cache or {}
    local cache=self._hu37_render_cache[key] or {}
    self._hu37_render_cache[key]=cache

    local armor_id=loadout.armor_variant or "level_1"
    local appearance=preview_workname .. ":" .. armor_id
    if cache.appearance~=appearance then
        HenchmenU37.apply_armor_variant(unit,armor_id)
        cache.appearance=appearance
    end

    local mask_path,mask_id,mask_blueprint=_hu37_preview_mask(preview_workname,loadout)
    local mask_signature=_hu37_signature({mask_path,mask_id,mask_blueprint})
    if cache.mask~=mask_signature then
        cache.mask=mask_signature
        _hu37_delete_preview_mask(self,unit)
        if mask_path then
            local ready_clbk=type(mask_blueprint)=="table" and callback(self,self,"clbk_mask_loaded",mask_blueprint) or nil
            self:set_character_mask(mask_path,unit,nil,mask_id,ready_clbk)
        end
    end

    local weapon_id
    for _,slot in ipairs({"primary","secondary"}) do
        local factory,blueprint,id=_hu37_preview_weapon(loadout,preview_workname,slot)
        if slot=="primary" then weapon_id=id end
        local switches=loadout[slot .. "_texture_switches"]
        local signature=_hu37_signature({factory,blueprint,switches})
        if cache[slot]~=signature then
            cache[slot]=signature
            if factory then
                self:_hu37_set_preview_weapon(unit,factory,blueprint,slot,switches)
            else
                self:_delete_character_weapon(unit,slot)
            end
        end
    end
    if cache.pose~=weapon_id or not cache.pose_set then
        local category=weapon_id and tweak_data.weapon[weapon_id] and tweak_data.weapon[weapon_id].category
        local pose_list=weapon_id and self._global_poses[weapon_id] or category and self._global_poses[category]
        self:_set_character_unit_pose(type(pose_list)=="table" and pose_list[1] or "husk_rifle1",unit)
        cache.pose=weapon_id
        cache.pose_set=true
    end

    local pos, rot = self:get_henchmen_positioning(index)
    unit:set_position(pos)
    unit:set_rotation(rot)
    local desired=self._hu37_visibility_by_index and self._hu37_visibility_by_index[index]
    self._character_visibilities[unit:key()] = desired~=false
    self:_chk_character_visibility(unit)

    return true
end

-- Vanilla mask callback chooses the player's equipped character sequence.
-- A crew mannequin has its own identity and must not use the player's mask.
local native_mask_loaded=MenuSceneManager.clbk_mask_unit_loaded
function MenuSceneManager:clbk_mask_unit_loaded(record,status,asset_type,asset_name)
    local owner=record and record.unit
    local workname=alive(owner) and self._hu37_preview_by_key and self._hu37_preview_by_key[owner:key()]
    if not workname then return native_mask_loaded(self,record,status,asset_type,asset_name) end
    if self._mask_units[owner:key()]~=record or record.ready or asset_name~=record.mask_name or status==false then return end
    local align=owner:get_object(Idstring("Head"))
    if not align then return end
    local mask=self:_spawn_mask(record.mask_name,false,align:position(),align:rotation(),record.mask_id)
    if not alive(mask) then return end
    record.mask_unit=mask
    record.ready=true
    local converted=CriminalsManager.convert_old_to_new_character_workname(workname)
    local char=tweak_data.blackmarket.characters.locked[converted] or tweak_data.blackmarket.characters[converted]
    local td=tweak_data.blackmarket.masks[record.mask_id]
    local seq=char and (td.skip_mask_on_sequence and char.mask_off_sequence or char.mask_on_sequence)
    if seq and owner:damage():has_sequence(seq) then owner:damage():run_sequence_simple(seq) end
    owner:link(align:name(),mask,mask:orientation_object():name())
    if record.ready_clbk then record.ready_clbk(mask); record.ready_clbk=nil end
    self:_chk_character_visibility(owner)
end

-- Keep the crew body visible while individual equipment streams.
local _hu37_native_visibility = MenuSceneManager._chk_character_visibility
function MenuSceneManager:_chk_character_visibility(unit)
    local key=unit:key()
    if not (self._hu37_preview_by_key and self._hu37_preview_by_key[key]) then
        return _hu37_native_visibility(self,unit)
    end
    local visible=self._character_visibilities[key] and true or false
    self:_set_character_and_outfit_visibility(unit,visible)
    if visible then
        for _,data in pairs(self._weapon_units[key] or {}) do
            if alive(data.unit) and not data.assembly_complete then self:_set_unit_enabled_tree(data.unit,false) end
        end
    end
end

-- Resource generations prevent a previous asynchronous assembly callback
-- from completing or texturing a newer equipment request for the same slot.
function MenuSceneManager:_hu37_set_preview_weapon(unit, factory_id, blueprint, weapon_type, texture_switches)
    self:_delete_character_weapon(unit,weapon_type)
    local key=unit:key()
    local ids_name=Idstring(tweak_data.weapon.factory[factory_id].unit)
    self._weapon_units[key]=self._weapon_units[key] or {}
    local record={unit=false,name=ids_name,assembly_complete=false}
    self._weapon_units[key][weapon_type]=record
    local params={owner=unit,factory_id=factory_id,blueprint=blueprint,type=weapon_type,
        _hu37_request=record,_hu37_texture_switches=texture_switches or {}}
    managers.dyn_resource:load(Idstring("unit"),ids_name,DynamicResourceManager.DYN_RESOURCES_PACKAGE,
        callback(self,self,"clbk_weapon_base_unit_loaded",params))
    self:_chk_character_visibility(unit)
end

local function _hu37_current_weapon(scene,params)
    local owner=params and params.owner
    if not alive(owner) then return nil end
    local weapons=scene._weapon_units[owner:key()]
    return weapons and weapons[params.type]
end
local _hu37_old_weapon_unit_loaded=MenuSceneManager.clbk_weapon_base_unit_loaded
function MenuSceneManager:clbk_weapon_base_unit_loaded(params,...)
    if params and params._hu37_request and _hu37_current_weapon(self,params)~=params._hu37_request then return end
    local result=_hu37_old_weapon_unit_loaded(self,params,...)
    local record=params and params._hu37_request and _hu37_current_weapon(self,params)
    if record and record==params._hu37_request and alive(record.unit) then
        local base=record.unit:base()
        if base and base.set_texture_switches then
            base:set_texture_switches(params._hu37_texture_switches)
            if base.apply_texture_switches then base:apply_texture_switches() end
        end
    end
    return result
end
local _hu37_old_weapon_assembled=MenuSceneManager.clbk_weapon_assembly_complete
function MenuSceneManager:clbk_weapon_assembly_complete(params,...)
    if params and params._hu37_request and _hu37_current_weapon(self,params)~=params._hu37_request then return end
    local result=_hu37_old_weapon_assembled(self,params,...)
    local record=params and params._hu37_request and _hu37_current_weapon(self,params)
    if record and record==params._hu37_request and alive(record.unit) then
        local base=record.unit:base()
        if base and base.set_texture_switches then
            base:set_texture_switches(params._hu37_texture_switches)
            if base.apply_texture_switches then base:apply_texture_switches() end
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
    self._hu37_visibility_by_index={true,true,true}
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
    self._hu37_visibility_by_index={false,false,false}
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

Hooks:PreHook(MenuSceneManager,"pre_unload","HenchmenU37_ReleasePreviewResources",function(self)
    for _,unit in pairs(self._hu37_henchmen_characters or {}) do
        if alive(unit) then _hu37_delete_character(self,unit) end
    end
    self._hu37_henchmen_characters={}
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
        self._hu37_visibility_by_index=self._hu37_visibility_by_index or {}
        local function set_one(profile_index)
            self._hu37_visibility_by_index[profile_index]=visible==true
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
