HenchmenU37 = HenchmenU37 or {}
HenchmenU37.VERSION = "0.10.15-alpha"
HenchmenU37.PREFIX = "HU37"
HenchmenU37.MAX_PROFILES = 3

local function _valid_index(index)
    index = tonumber(index) or 1
    return math.max(1, math.min(HenchmenU37.MAX_PROFILES, math.floor(index)))
end

local function _safe_factory_id(factory_id)
    return type(factory_id) == "string" and tweak_data and tweak_data.weapon and tweak_data.weapon.factory and tweak_data.weapon.factory[factory_id]
end


-- The U37 player default mask is a character-dependent unit path. Never ask
-- BlackMarketManager:mask_unit_name_by_mask_id for a bot's character_locked
-- mask: that native API resolves the LOCAL player's preferred character.
local _default_mask = "character_locked"
local _worknames = {dallas = "russian", wolf = "german", chains = "spanish", hoxton = "american"}
function HenchmenU37.resolve_mask_unit(character, mask_id)
    local masks = tweak_data.blackmarket and tweak_data.blackmarket.masks or {}
    if mask_id and mask_id ~= _default_mask then
        local def = masks[mask_id]
        if def and def.unit then return def.unit, mask_id end
    end
    local workname = _worknames[character] or character
    local effective = CriminalsManager and CriminalsManager.convert_old_to_new_character_workname and CriminalsManager.convert_old_to_new_character_workname(workname) or workname
    local static = managers.criminals and managers.criminals.character_static_data_by_name and (managers.criminals:character_static_data_by_name(character) or managers.criminals:character_static_data_by_name(workname))
    local ai_mask_id = static and static.ai_mask_id or effective
    local def = ai_mask_id and masks[ai_mask_id]
    local unit = def and def.unit or masks.character_locked and masks.character_locked[effective]
    return unit, _default_mask
end

-- Verified against U37 CharacterTweakData.weapons_of_choice. The unit names
-- are native NPC weapons; these player factory IDs are display equivalents.
-- The profile still stores nil for an unmodified/native loadout.
local _native_weapon_display = {
    russian = {primary = "wpn_fps_ass_akm", secondary = "wpn_fps_pis_beretta"},
    german = {primary = "wpn_fps_smg_mp5"},
    spanish = {primary = "wpn_fps_ass_m4", secondary = "wpn_fps_smg_mac10"},
    american = {primary = "wpn_fps_ass_akm", secondary = "wpn_fps_pis_1911"}
}
function HenchmenU37.default_weapon_source_factory(character, slot)
    local workname = _worknames[character] or character
    if slot == 1 or slot == "secondaries" then slot = "secondary"
    elseif slot == 2 or slot == "primaries" or not slot then slot = "primary" end
    local mapping = _native_weapon_display[workname]
    local factory_id = mapping and mapping[slot]
    return _safe_factory_id(factory_id) and factory_id or nil
end

function HenchmenU37.get_default_weapon_id(character, slot)
    local factory_id = HenchmenU37.default_weapon_source_factory(character, slot)
    return factory_id and managers.weapon_factory and managers.weapon_factory:get_weapon_id_by_factory_id(factory_id) or nil
end

local function _normalize_default_mask(loadout)
    if not loadout.mask or loadout.mask == _default_mask then
        loadout.mask = _default_mask
        loadout.mask_slot, loadout.mask_blueprint, loadout.mask_name = nil, nil, nil
    end
    return loadout
end

-- Pure helper shared with the crafted Team AI weapon base. `spread_stat` is
-- NewRaycastWeaponBase._spread after its normal factory-blueprint stat pass.
function HenchmenU37.calculate_weapon_spread_axes(weapon_tweak, spread_stat, is_moving, spread_multi)
    local spread_values = type(weapon_tweak) == "table" and weapon_tweak.spread
    if type(spread_values) ~= "table" then
        return 3, 3
    end

    local pose = is_moving and "moving_standing" or "standing"
    local pose_spread = spread_values[pose] or spread_values.standing or 3
    local multiplier = tonumber(spread_stat) or 1

    local spread_x, spread_y
    if type(pose_spread) == "table" then
        spread_x = (tonumber(pose_spread[1] or pose_spread[2]) or 3) * multiplier
        spread_y = (tonumber(pose_spread[2] or pose_spread[1]) or 3) * multiplier
    else
        spread_x = (tonumber(pose_spread) or 3) * multiplier
        spread_y = spread_x
    end

    -- Newer weapon parts can provide a separate two-axis spread multiplier.
    -- It is deliberately optional so ordinary Update 37.1 parts keep their
    -- native spread values unchanged.
    if type(spread_multi) == "table" then
        spread_x = spread_x * (tonumber(spread_multi[1]) or 0)
        spread_y = spread_y * (tonumber(spread_multi[2]) or 0)
    end

    return spread_x, spread_y
end


local function _encode_texture_switches(texture_switches)
    if type(texture_switches) ~= "table" then
        return ""
    end

    local keys = {}
    for part_id, data_string in pairs(texture_switches) do
        if type(part_id) == "string" and (type(data_string) == "string" or type(data_string) == "number") then
            table.insert(keys, part_id)
        end
    end
    table.sort(keys)

    local encoded = {}
    for _, part_id in ipairs(keys) do
        local data_string = tostring(texture_switches[part_id])
        local safe_part = string.gsub(part_id, "([^%w%-_%.])", function(char)
            return string.format("%%%02X", string.byte(char))
        end)
        local safe_data = string.gsub(data_string, "([^%w%-_%.])", function(char)
            return string.format("%%%02X", string.byte(char))
        end)
        table.insert(encoded, safe_part .. "=" .. safe_data)
    end

    return table.concat(encoded, ";")
end

local function _decode_texture_switches(value)
    local result = {}
    if type(value) ~= "string" or value == "" then
        return result
    end

    for entry in string.gmatch(value, "[^;]+") do
        local separator = string.find(entry, "=", 1, true)
        if separator then
            local part_id = string.sub(entry, 1, separator - 1)
            local data_string = string.sub(entry, separator + 1)
            part_id = string.gsub(part_id, "%%(%x%x)", function(hex)
                return string.char(tonumber(hex, 16))
            end)
            data_string = string.gsub(data_string, "%%(%x%x)", function(hex)
                return string.char(tonumber(hex, 16))
            end)
            if part_id ~= "" and data_string ~= "" then
                result[part_id] = data_string
            end
        end
    end

    return result
end

local function _crafted_weapon_string(category, slot, factory_id)
    if not slot or not factory_id then
        return ""
    end

    local crafted = managers.blackmarket:get_crafted_category_slot(category, slot)
    if not crafted or not crafted.blueprint then
        return ""
    end

    local ok, value = pcall(function()
        return managers.weapon_factory:blueprint_to_string(factory_id, crafted.blueprint)
    end)

    return ok and value or ""
end

function HenchmenU37.serialize_loadout(index, loadout)
    loadout = loadout or managers.blackmarket:henchman_loadout(index)
    index = _valid_index(index)

    local primary = loadout.primary or ""
    local secondary = loadout.secondary or ""
    local primary_blueprint = loadout.primary_blueprint_string
    local secondary_blueprint = loadout.secondary_blueprint_string

    -- Backward compatibility for profiles created before blueprint snapshots
    -- were stored: resolve from the currently selected crafted slot once.
    if not primary_blueprint then
        primary_blueprint = _crafted_weapon_string("primaries", loadout.primary_slot, primary)
    end
    if not secondary_blueprint then
        secondary_blueprint = _crafted_weapon_string("secondaries", loadout.secondary_slot, secondary)
    end

    local primary_weapon_id = loadout.primary_weapon_id
    local secondary_weapon_id = loadout.secondary_weapon_id
    if not primary_weapon_id and primary ~= "" then
        local base_factory_id = string.gsub(primary, "_npc$", "")
        primary_weapon_id = managers.weapon_factory:get_weapon_id_by_factory_id(base_factory_id) or ""
    end
    if not secondary_weapon_id and secondary ~= "" then
        local base_factory_id = string.gsub(secondary, "_npc$", "")
        secondary_weapon_id = managers.weapon_factory:get_weapon_id_by_factory_id(base_factory_id) or ""
    end

    -- Version 5 adds per-part weapon texture switches. Version 3 and 4
    -- remain readable for mixed-version sessions.
    return table.concat({
        HenchmenU37.PREFIX,
        "5",
        tostring(index),
        primary,
        primary_blueprint or "",
        primary_weapon_id or "",
        secondary,
        secondary_blueprint or "",
        secondary_weapon_id or "",
        loadout.ability or "",
        loadout.skill or "",
        loadout.mask or _default_mask,
        loadout.mask_blueprint and loadout.mask_blueprint.color and loadout.mask_blueprint.color.id or "",
        loadout.mask_blueprint and loadout.mask_blueprint.pattern and loadout.mask_blueprint.pattern.id or "",
        loadout.mask_blueprint and loadout.mask_blueprint.material and loadout.mask_blueprint.material.id or "",
        loadout.armor_variant or "level_1",
        _encode_texture_switches(loadout.primary_texture_switches),
        _encode_texture_switches(loadout.secondary_texture_switches)
    }, "|")
end

function HenchmenU37.is_payload(value)
    return type(value) == "string" and string.sub(value, 1, #HenchmenU37.PREFIX + 1) == HenchmenU37.PREFIX .. "|"
end

function HenchmenU37.deserialize_loadout(value)
    if not HenchmenU37.is_payload(value) then
        return nil
    end

    local fields = string.split(value, "|", true)
    if fields[1] ~= HenchmenU37.PREFIX or (fields[2] ~= "3" and fields[2] ~= "4" and fields[2] ~= "5") then
        return nil
    end

    local index = _valid_index(fields[3])
    local result = {
        profile_index = index,
        primary = fields[4] ~= "" and fields[4] or nil,
        primary_blueprint_string = fields[5] or "",
        primary_weapon_id = fields[6] ~= "" and fields[6] or nil,
        secondary = fields[7] ~= "" and fields[7] or nil,
        secondary_blueprint_string = fields[8] or "",
        secondary_weapon_id = fields[9] ~= "" and fields[9] or nil,
        ability = fields[10] ~= "" and fields[10] or nil,
        skill = fields[11] ~= "" and fields[11] or nil,
        mask = fields[12] and fields[12] ~= "" and fields[12] or _default_mask,
        armor_variant = (fields[2] == "4" or fields[2] == "5") and fields[16] ~= "" and fields[16] or "level_1",
        primary_texture_switches = fields[2] == "5" and _decode_texture_switches(fields[17]) or {},
        secondary_texture_switches = fields[2] == "5" and _decode_texture_switches(fields[18]) or {}
    }

    if result.mask ~= _default_mask and tweak_data.blackmarket.masks[result.mask] and tweak_data.blackmarket.masks[result.mask].unit then
        result.mask_blueprint = {
            color = {id = fields[13] ~= "" and fields[13] or "nothing"},
            pattern = {id = fields[14] ~= "" and fields[14] or "no_color_no_material"},
            material = {id = fields[15] ~= "" and fields[15] or "plastic"}
        }
    else
        result.mask = _default_mask
    end

    return _normalize_default_mask(result)
end

function HenchmenU37._apply_factory_weapon(unit, factory_id, blueprint_string, weapon_id, texture_switches, selection_index, equip)
    if not alive(unit) or not _safe_factory_id(factory_id) then
        return false
    end
    if type(weapon_id) ~= "string" or not tweak_data.weapon[weapon_id] then
        Application:error("[HenchmenU37] Missing source weapon tweak data", tostring(weapon_id), tostring(factory_id))
        return false
    end

    local inventory = unit:inventory()
    if not inventory or not inventory.add_unit_by_factory_blueprint then
        return false
    end

    local blueprint
    if type(blueprint_string) == "string" and blueprint_string ~= "" then
        local ok, unpacked = pcall(function()
            return managers.weapon_factory:unpack_blueprint_from_string(factory_id, blueprint_string)
        end)
        if not ok or type(unpacked) ~= "table" then
            Application:error("[HenchmenU37] Could not unpack saved weapon blueprint", tostring(factory_id))
            return false
        end
        blueprint = unpacked
    else
        blueprint = managers.weapon_factory:get_default_blueprint_by_factory_id(factory_id)
    end

    local new_weapon = inventory:add_unit_by_factory_blueprint(
        factory_id,
        equip,
        true,
        blueprint,
        texture_switches,
        nil,
        weapon_id,
        selection_index
    )
    return alive(new_weapon)
end

function HenchmenU37.apply_armor_variant(unit, armor_id)
    if not alive(unit) then
        return false
    end

    armor_id = armor_id or "level_1"
    -- The gameplay armor selection must survive even if this character's
    -- model has no matching visual armor sequence (including client husks).
    local base = unit.base and unit:base()
    if base and base._tweak_table then base._hu37_armor_variant=armor_id end
    HenchmenU37._armor_variant_by_unit_key = HenchmenU37._armor_variant_by_unit_key or {}
    local unit_key
    if unit.key then
        local key_ok, key_value = pcall(function() return unit:key() end)
        if key_ok then
            unit_key = key_value
        end
    end
    if unit_key and HenchmenU37._armor_variant_by_unit_key[unit_key] == armor_id then
        return true
    end
    local armor = tweak_data.blackmarket and tweak_data.blackmarket.armors and tweak_data.blackmarket.armors[armor_id]
    local damage = unit:damage()
    local sequence = armor and armor.sequence
    if not sequence or not damage or not damage.has_sequence or not damage.run_sequence_simple then
        return false
    end

    local has_sequence_ok, has_sequence = pcall(function()
        return damage:has_sequence(sequence)
    end)
    if not has_sequence_ok or not has_sequence then
        return false
    end

    local applied = pcall(function()
        damage:run_sequence_simple(sequence)
    end)
    if applied and unit_key then
        HenchmenU37._armor_variant_by_unit_key[unit_key] = armor_id
    end
    return applied
end

function HenchmenU37.clear_armor_variant_cache(unit)
    if not unit or not unit.key or not HenchmenU37._armor_variant_by_unit_key then
        return
    end
    local key_ok, unit_key = pcall(function() return unit:key() end)
    if key_ok and unit_key then
        HenchmenU37._armor_variant_by_unit_key[unit_key] = nil
    end
end

function HenchmenU37.apply_loadout(unit, loadout)
    if not alive(unit) or type(loadout) ~= "table" then
        return
    end

    local base = unit:base()
    local inventory = unit:inventory()
    if not base or not inventory then
        return
    end
    base._hu37_armor_variant=loadout.armor_variant or "level_1"

    local previous_selection = inventory:equipped_selection()
    local applied_any = false

    -- PAYDAY 2's TeamAI inventory uses NPC selection 2 for its primary and
    -- selection 1 for its secondary. Player BlackMarket category names are not
    -- the same as those internal selection indexes.
    if loadout.primary then
        applied_any = HenchmenU37._apply_factory_weapon(
            unit,
            loadout.primary,
            loadout.primary_blueprint_string,
            loadout.primary_weapon_id,
            loadout.primary_texture_switches,
            2,
            previous_selection == 2 or not previous_selection
        ) or applied_any
    elseif inventory.restore_henchman_default_weapon then
        applied_any = inventory:restore_henchman_default_weapon(2, previous_selection == 2 or not previous_selection) or applied_any
    end

    if loadout.secondary then
        applied_any = HenchmenU37._apply_factory_weapon(
            unit,
            loadout.secondary,
            loadout.secondary_blueprint_string,
            loadout.secondary_weapon_id,
            loadout.secondary_texture_switches,
            1,
            previous_selection == 1 or (not previous_selection and not loadout.primary)
        ) or applied_any
    elseif inventory.restore_henchman_default_weapon then
        applied_any = inventory:restore_henchman_default_weapon(1, previous_selection == 1 or (not previous_selection and not loadout.primary)) or applied_any
    end

    if applied_any and not inventory:equipped_selection() then
        if inventory:is_selection_available(2) then
            inventory:equip_selection(2, true)
        elseif inventory:is_selection_available(1) then
            inventory:equip_selection(1, true)
        end
    end

    HenchmenU37.apply_armor_variant(unit, loadout.armor_variant)

    local character_name = managers.criminals:character_name_by_unit(unit)
    if character_name then
        HenchmenU37.apply_character_appearance(character_name, loadout)
    end

    if base.set_henchman_loadout then
        base:set_henchman_loadout(loadout)
    end
end

Hooks:PostHook(BlackMarketManager, "_setup", "HenchmenU37_BlackMarketSetup", function(self)
    self._defaults.henchman = self._defaults.henchman or {}
    self._defaults.henchman.mask = self._defaults.henchman.mask or "character_locked"
    self._global._preferred_henchmen = self._global._preferred_henchmen or {}
    self._global._selected_henchmen = self._global._selected_henchmen or {}
    self._global._active_henchmen_profile = _valid_index(self._global._active_henchmen_profile)
end)

function BlackMarketManager:preferred_henchmen(index)
    self._global._preferred_henchmen = self._global._preferred_henchmen or {}
    if index then
        return self._global._preferred_henchmen[index]
    end
    return self._global._preferred_henchmen
end

function BlackMarketManager:set_preferred_henchmen(index, character)
    index = _valid_index(index)
    self._global._preferred_henchmen = self._global._preferred_henchmen or {}
    local list = self._global._preferred_henchmen

    if character then
        local character_name = CriminalsManager.convert_old_to_new_character_workname(character)
        local character_data = tweak_data.blackmarket.characters[character] or (tweak_data.blackmarket.characters.locked and tweak_data.blackmarket.characters.locked[character_name])
        if character_data and character_data.dlc and managers.dlc and not managers.dlc:is_dlc_unlocked(character_data.dlc) then
            return false
        end

        -- Keep profile indices stable. Removing with table.remove would shift
        -- profile 2 into profile 1 and silently change unrelated loadouts.
        for i = 1, HenchmenU37.MAX_PROFILES do
            if i ~= index and list[i] == character then
                list[i] = nil
            end
        end
        list[index] = character
    else
        list[index] = nil
    end

    return true
end


function BlackMarketManager:selected_henchmen_profile()
    self._global._active_henchmen_profile = _valid_index(self._global._active_henchmen_profile)
    return self._global._active_henchmen_profile
end

function BlackMarketManager:set_selected_henchmen_profile(index)
    index = _valid_index(index)
    self._global._active_henchmen_profile = index
    return index
end

function BlackMarketManager:henchman_loadout(index)
    index = _valid_index(index)
    self._global._selected_henchmen = self._global._selected_henchmen or {}
    if not self._global._selected_henchmen[index] then
        self._global._selected_henchmen[index] = deep_clone(self._defaults.henchman)
    end
    return _normalize_default_mask(self._global._selected_henchmen[index])
end

function BlackMarketManager:set_henchman_loadout(index, loadout)
    index = _valid_index(index)
    self._global._selected_henchmen = self._global._selected_henchmen or {}
    self._global._selected_henchmen[index] = _normalize_default_mask(deep_clone(loadout or self._defaults.henchman))
end

function BlackMarketManager:reset_henchman_loadout(index)
    index = _valid_index(index)
    self._global._selected_henchmen = self._global._selected_henchmen or {}
    self._global._selected_henchmen[index] = nil
end

function BlackMarketManager:set_henchman_weapon(index, category, slot)
    local key, slot_key
    if category == "primaries" then
        key, slot_key = "primary", "primary_slot"
    elseif category == "secondaries" then
        key, slot_key = "secondary", "secondary_slot"
    else
        return false, "invalid_category"
    end

    local loadout = self:henchman_loadout(index)
    if not slot then
        loadout[key] = nil
        loadout[slot_key] = nil
        loadout[key .. "_blueprint_string"] = nil
        loadout[key .. "_texture_switches"] = nil
        loadout[key .. "_source_factory_id"] = nil
        loadout[key .. "_weapon_id"] = nil
        loadout[key .. "_name"] = nil
        return true
    end

    local crafted = self:get_crafted_category_slot(category, slot)
    if not crafted or not crafted.factory_id or not crafted.blueprint then
        return false, "crafted_weapon_missing"
    end

    local npc_factory_id = crafted.factory_id .. "_npc"
    if not tweak_data.weapon.factory[npc_factory_id] then
        return false, "npc_factory_missing"
    end

    local npc_factory = tweak_data.weapon.factory[npc_factory_id]
    local allowed_parts = {}
    for _, part_id in ipairs(npc_factory.uses_parts or {}) do
        allowed_parts[part_id] = true
    end
    for _, part_id in ipairs(crafted.blueprint) do
        if not allowed_parts[part_id] then
            return false, "blueprint_part_not_supported_by_npc_factory"
        end
    end

    local ok, blueprint_string = pcall(function()
        return managers.weapon_factory:blueprint_to_string(npc_factory_id, crafted.blueprint)
    end)
    if not ok or type(blueprint_string) ~= "string" then
        return false, "blueprint_serialize_failed"
    end
    local roundtrip_ok, roundtrip = pcall(function()
        return managers.weapon_factory:unpack_blueprint_from_string(npc_factory_id, blueprint_string)
    end)
    if not roundtrip_ok or type(roundtrip) ~= "table" or #roundtrip ~= #crafted.blueprint then
        return false, "blueprint_roundtrip_failed"
    end
    for part_index, part_id in ipairs(crafted.blueprint) do
        if roundtrip[part_index] ~= part_id then
            return false, "blueprint_roundtrip_mismatch"
        end
    end

    local weapon_id = crafted.weapon_id or managers.weapon_factory:get_weapon_id_by_factory_id(crafted.factory_id)
    if not weapon_id or not tweak_data.weapon[weapon_id] then
        return false, "weapon_tweak_data_missing"
    end

    loadout[key] = npc_factory_id
    loadout[slot_key] = slot
    loadout[key .. "_blueprint_string"] = blueprint_string
    loadout[key .. "_texture_switches"] = deep_clone(crafted.texture_switches or {})
    loadout[key .. "_source_factory_id"] = crafted.factory_id
    loadout[key .. "_weapon_id"] = weapon_id
    loadout[key .. "_name"] = self:get_weapon_name_by_category_slot(category, slot)
    return true
end

-- Weapon factories contain every compatible part, including locked DLC and
-- drop-only mods. Keep the Henchmen editor within the player's actual access:
-- current/other Crafted builds, inventory-owned mods, free content and owned DLC.
function HenchmenU37.weapon_part_is_available(blackmarket, part_id, current_blueprint)
    if type(part_id) ~= "string" or part_id == "" then
        return false
    end

    if table.contains(current_blueprint or {}, part_id) then
        return true
    end

    local crafted_items = blackmarket and blackmarket._global and blackmarket._global.crafted_items
    for _, category_items in pairs(crafted_items or {}) do
        for _, crafted in pairs(category_items or {}) do
            if type(crafted) == "table" and table.contains(crafted.blueprint or {}, part_id) then
                return true
            end
        end
    end

    local mod_data = tweak_data.blackmarket and tweak_data.blackmarket.weapon_mods and tweak_data.blackmarket.weapon_mods[part_id]
    if not mod_data then
        return true
    end

    -- A DLC-tagged drop attachment can require both the DLC entitlement and
    -- the actual inventory item. Do not treat owning the DLC as ownership of
    -- every random-drop weapon modification from that pack.
    local dlcs = {}
    if mod_data.dlc then
        table.insert(dlcs, mod_data.dlc)
    end
    for _, dlc in ipairs(mod_data.dlcs or {}) do
        table.insert(dlcs, dlc)
    end

    if #dlcs > 0 then
        local has_any_dlc = false
        for _, dlc in ipairs(dlcs) do
            local is_free = tweak_data.dlc and tweak_data.dlc[dlc] and tweak_data.dlc[dlc].free
            local has_dlc = false
            if is_free then
                has_dlc = true
            elseif managers.dlc and managers.dlc.has_dlc then
                local ok, result = pcall(function() return managers.dlc:has_dlc(dlc) end)
                has_dlc = ok and result == true
            end
            if has_dlc then
                has_any_dlc = true
                break
            end
        end
        if not has_any_dlc then
            return false
        end
    end

    -- PC/PCS and infamous mods are inventory unlocks. `is_a_unlockable`
    -- changes the price/consumption rules, not whether the item is unlocked.
    if mod_data.pc or mod_data.pcs or mod_data.infamous or mod_data.is_a_unlockable then
        if blackmarket and blackmarket.has_inventory_item then
            local ok, has_item = pcall(function()
                return blackmarket:has_inventory_item("normal", "weapon_mods", part_id)
            end)
            return ok and has_item == true
        end
        return false
    end

    return true
end

-- Return the saved NPC-factory blueprint for a profile weapon. The snapshot is
-- independent of the source inventory slot and can be edited without changing
-- the player's own Crafted weapon.
function BlackMarketManager:henchman_weapon_mod_data(index, category)
    local key = category == "primaries" and "primary" or category == "secondaries" and "secondary"
    if not key then
        return nil, nil, nil, "invalid_category"
    end

    local loadout = self:henchman_loadout(index)
    local factory_id = loadout[key]
    if not _safe_factory_id(factory_id) then
        return nil, nil, nil, "weapon_not_selected"
    end

    local blueprint
    local blueprint_string = loadout[key .. "_blueprint_string"]
    if type(blueprint_string) == "string" and blueprint_string ~= "" then
        local ok, result = pcall(function()
            return managers.weapon_factory:unpack_blueprint_from_string(factory_id, blueprint_string)
        end)
        if not ok or type(result) ~= "table" then
            return nil, nil, nil, "blueprint_unserialize_failed"
        end
        blueprint = result
    else
        blueprint = deep_clone(managers.weapon_factory:get_default_blueprint_by_factory_id(factory_id) or {})
    end

    local parts_by_type = managers.weapon_factory:get_parts_from_factory_id(factory_id)
    if type(parts_by_type) ~= "table" then
        return nil, nil, nil, "factory_parts_missing"
    end

    return factory_id, blueprint, parts_by_type
end

-- Replace or remove one attachment category in the saved bot blueprint.
-- The method validates the NPC factory allow-list, forbidden-part rules and
-- serialization round-trip before committing the change.
function BlackMarketManager:set_henchman_weapon_part(index, category, part_type, part_id)
    if type(part_type) ~= "string" or part_type == "" then
        return false, "invalid_part_type"
    end

    local key = category == "primaries" and "primary" or category == "secondaries" and "secondary"
    if not key then
        return false, "invalid_category"
    end

    local factory_id, blueprint, parts_by_type, reason = self:henchman_weapon_mod_data(index, category)
    if not factory_id then
        return false, reason or "weapon_not_selected"
    end

    local factory_data = tweak_data.weapon.factory[factory_id]
    local factory_parts = parts_by_type[part_type]
    if type(factory_parts) ~= "table" then
        return false, "part_type_not_supported"
    end

    local is_optional = table.contains(factory_data.optional_types or {}, part_type)
    if part_id ~= nil and part_id ~= "" then
        local allowed = table.contains(factory_parts, part_id)
        local part_data = tweak_data.weapon.factory.parts[part_id]
        if not allowed or not part_data or part_data.type ~= part_type then
            return false, "part_not_allowed"
        end
        if not HenchmenU37.weapon_part_is_available(self, part_id, blueprint) then
            return false, "part_not_unlocked"
        end
    elseif not is_optional then
        return false, "part_type_required"
    else
        part_id = nil
    end

    local next_blueprint = deep_clone(blueprint)
    for i = #next_blueprint, 1, -1 do
        local existing_id = next_blueprint[i]
        local existing_data = tweak_data.weapon.factory.parts[existing_id]
        if existing_data and existing_data.type == part_type then
            table.remove(next_blueprint, i)
        end
    end

    if part_id then
        table.insert(next_blueprint, part_id)
    end

    local ok_forbidden, forbidden = pcall(function()
        return managers.weapon_factory:_get_forbidden_parts(factory_id, next_blueprint)
    end)
    if not ok_forbidden or type(forbidden) ~= "table" then
        return false, "forbidden_parts_check_failed"
    end

    -- Removing a part may make an attachment incompatible. Remove only the
    -- now-forbidden dependent parts, but never silently discard the user's
    -- newly selected part.
    for i = #next_blueprint, 1, -1 do
        local existing_id = next_blueprint[i]
        if forbidden[existing_id] then
            if existing_id == part_id then
                return false, "selected_part_forbidden"
            end
            table.remove(next_blueprint, i)
        end
    end

    if part_id and not table.contains(next_blueprint, part_id) then
        return false, "selected_part_removed"
    end

    local ok_assembled, assembled = pcall(function()
        return managers.weapon_factory:get_assembled_blueprint(factory_id, next_blueprint)
    end)
    if not ok_assembled or type(assembled) ~= "table" then
        return false, "blueprint_assembly_failed"
    end
    for _, assembled_id in ipairs(assembled) do
        if not tweak_data.weapon.factory.parts[assembled_id] then
            return false, "assembled_part_missing"
        end
    end

    local ok_pack, new_string = pcall(function()
        return managers.weapon_factory:blueprint_to_string(factory_id, next_blueprint)
    end)
    if not ok_pack or type(new_string) ~= "string" then
        return false, "blueprint_serialize_failed"
    end

    local ok_unpack, roundtrip = pcall(function()
        return managers.weapon_factory:unpack_blueprint_from_string(factory_id, new_string)
    end)
    if not ok_unpack or type(roundtrip) ~= "table" or #roundtrip ~= #next_blueprint then
        return false, "blueprint_roundtrip_failed"
    end
    for i, id in ipairs(next_blueprint) do
        if roundtrip[i] ~= id then
            return false, "blueprint_roundtrip_mismatch"
        end
    end

    local loadout = self:henchman_loadout(index)
    loadout[key .. "_blueprint_string"] = new_string

    -- Texture switches belong to individual parts. Do not leave stale choices
    -- behind when an edited blueprint removes the part that owned the switch.
    local texture_switches = loadout[key .. "_texture_switches"]
    if type(texture_switches) == "table" then
        local assembled_set = {}
        for _, assembled_id in ipairs(assembled) do
            assembled_set[assembled_id] = true
        end
        for switched_part_id in pairs(texture_switches) do
            if not assembled_set[switched_part_id] then
                texture_switches[switched_part_id] = nil
            end
        end
    end

    return true
end

function BlackMarketManager:set_henchman_ability(index, ability_id)
    local definitions = tweak_data.upgrades and tweak_data.upgrades.crew_ability_definitions or {}
    if ability_id and ability_id ~= "" and not definitions[ability_id] then
        return false, "unknown_crew_ability"
    end

    index = _valid_index(index)
    if ability_id and ability_id ~= "" then
        for other_index = 1, HenchmenU37.MAX_PROFILES do
            if other_index ~= index then
                local other = self:henchman_loadout(other_index)
                if other.ability == ability_id then
                    -- The current game's selector moves a bonus between crew slots.
                    other.ability = nil
                    other.ability_name = nil
                end
            end
        end
    end

    local loadout = self:henchman_loadout(index)
    loadout.ability = ability_id and ability_id ~= "" and ability_id or nil
    loadout.ability_name = loadout.ability and managers.localization:text(definitions[loadout.ability].name_id) or nil
    return true
end

function BlackMarketManager:set_henchman_skill(index, skill_id)
    local definitions = tweak_data.upgrades and tweak_data.upgrades.crew_skill_definitions or {}
    if skill_id and skill_id ~= "" and not definitions[skill_id] then
        return false, "unknown_crew_skill"
    end

    index = _valid_index(index)
    if skill_id and skill_id ~= "" then
        for other_index = 1, HenchmenU37.MAX_PROFILES do
            if other_index ~= index then
                local other = self:henchman_loadout(other_index)
                if other.skill == skill_id then
                    -- The current game's selector moves a bonus between crew slots.
                    other.skill = nil
                    other.skill_name = nil
                end
            end
        end
    end

    local loadout = self:henchman_loadout(index)
    loadout.skill = skill_id and skill_id ~= "" and skill_id or nil
    loadout.skill_name = loadout.skill and managers.localization:text(definitions[loadout.skill].name_id) or nil
    return true
end

function BlackMarketManager:set_henchman_armor_variant(index, armor_id)
    local armors = tweak_data.blackmarket and tweak_data.blackmarket.armors or {}
    armor_id = armor_id or "level_1"
    local definition = armors[armor_id]
    if not definition or not definition.sequence then
        return false, "invalid_armor_variant"
    end

    local loadout = self:henchman_loadout(index)
    loadout.armor_variant = armor_id

    -- Update a currently spawned profile immediately on the host. The client
    -- also receives the same value through the versioned HU37 set_unit payload.
    local slots = managers.criminals and managers.criminals._loadout_slots
    local slot = slots and slots[_valid_index(index)]
    local character_name = slot and slot.character
    local unit = character_name and managers.criminals:character_unit_by_name(character_name)
    if alive(unit) then
        HenchmenU37.apply_armor_variant(unit, armor_id)
    end

    return true
end

function BlackMarketManager:set_henchman_mask(index, slot)
    local loadout = self:henchman_loadout(index)

    if not slot or slot == 0 or slot == _default_mask then
        loadout.mask = _default_mask
        loadout.mask_slot = nil
        loadout.mask_blueprint = nil
        loadout.mask_name = nil
        return true
    end

    slot = tonumber(slot)
    if not slot then return false, "mask_slot_locked" end
    local crafted = self:get_crafted_category_slot("masks", slot)
    if crafted and crafted.mask_id == _default_mask then
        return self:set_henchman_mask(index, nil)
    end
    if not self:is_mask_slot_unlocked(slot) then return false, "mask_slot_locked" end
    if not crafted or not crafted.mask_id or not crafted.blueprint then
        return false, "crafted_mask_missing"
    end
    local mask_data = tweak_data.blackmarket.masks[crafted.mask_id]
    if not mask_data or not mask_data.unit then
        return false, "mask_definition_missing"
    end

    loadout.mask = crafted.mask_id
    loadout.mask_slot = slot
    loadout.mask_blueprint = deep_clone(crafted.blueprint)
    loadout.mask_name = self:get_mask_name_by_category_slot("masks", slot)
    return true
end

function HenchmenU37.apply_character_appearance(character_name, loadout)
    if not character_name or type(loadout) ~= "table" or not managers.criminals then
        return
    end

    -- Update 37.1 CriminalsManager does not expose character_by_name(). Its
    -- public lookup methods return the static character data, the mutable
    -- character data table, and the live unit separately.
    local criminals = managers.criminals
    if not criminals.character_static_data_by_name
        or not criminals.character_data_by_name
        or not criminals.character_unit_by_name then
        return
    end

    local static_data = criminals:character_static_data_by_name(character_name)
    local character_data = criminals:character_data_by_name(character_name)
    local unit = criminals:character_unit_by_name(character_name)
    if not static_data or not character_data then
        return
    end

    local desired_mask_obj, desired_mask_id = HenchmenU37.resolve_mask_unit(character_name, loadout.mask)
    if not desired_mask_obj then return end
    -- Native AI character data has no mask_id or blueprint for its stock mask.
    local desired_blueprint
    if desired_mask_id == _default_mask then
        desired_mask_id = nil
    else
        desired_blueprint = loadout.mask_blueprint and deep_clone(loadout.mask_blueprint) or nil
    end

    local old_blueprint = character_data.mask_blueprint or {}
    local new_blueprint = desired_blueprint or {}
    local blueprint_changed = (old_blueprint.color and old_blueprint.color.id) ~= (new_blueprint.color and new_blueprint.color.id)
        or (old_blueprint.pattern and old_blueprint.pattern.id) ~= (new_blueprint.pattern and new_blueprint.pattern.id)
        or (old_blueprint.material and old_blueprint.material.id) ~= (new_blueprint.material and new_blueprint.material.id)
    local changed = character_data.mask_id ~= desired_mask_id
        or character_data.mask_obj ~= desired_mask_obj
        or blueprint_changed

    character_data.mask_id = desired_mask_id
    character_data.mask_obj = desired_mask_obj
    character_data.mask_blueprint = desired_blueprint

    -- On the host this usually runs before TeamAIMovement preloads the mask.
    -- On clients it runs after the versioned loadout RPC, so refresh a mask that
    -- may already have been spawned from the vanilla character default.
    if changed and alive(unit) and unit:inventory() and unit:inventory()._mask_unit_name then
        local inventory = unit:inventory()
        local mask_was_visible = inventory._mask_visibility and true or false
        if inventory.set_mask_visibility then
            inventory:set_mask_visibility(false)
        end
        if inventory._unload_mask then
            inventory:_unload_mask()
        end
        if inventory.preload_mask then
            inventory:preload_mask()
        end
        if inventory.set_mask_visibility then
            inventory:set_mask_visibility(mask_was_visible)
        end
    end
end

function HenchmenU37.prepare_character_loadout(character_name)
    if not character_name or not managers.criminals or not managers.criminals._reserve_loadout_for then
        return
    end

    local loadout = managers.criminals:_reserve_loadout_for(character_name)
    HenchmenU37.apply_character_appearance(character_name, loadout)
    return loadout
end

function BlackMarketManager:henchman_loadout_string_from_loadout(loadout, index)
    return HenchmenU37.serialize_loadout(index or 1, loadout)
end

function BlackMarketManager:unpack_henchman_loadout_string(value)
    return HenchmenU37.deserialize_loadout(value)
end



-- The contemporary CrewManagementGui calls this misspelled vanilla API.
-- Update 37.1 does not provide it, so install a profile-aware fallback only
-- after this hook has attached the Henchmen loadout methods to the current
-- BlackMarketManager class. A native implementation always takes precedence.
if type(BlackMarketManager.verfify_crew_loadout) ~= "function" then
    function BlackMarketManager:verfify_crew_loadout()
        if type(self.henchman_loadout) ~= "function" then
            return false
        end

        local upgrades = tweak_data and tweak_data.upgrades or {}
        local skill_definitions = upgrades.crew_skill_definitions or {}
        local ability_definitions = upgrades.crew_ability_definitions or {}
        local armor_definitions = tweak_data and tweak_data.blackmarket and tweak_data.blackmarket.armors or {}
        local mask_definitions = tweak_data and tweak_data.blackmarket and tweak_data.blackmarket.masks or {}

        local function crafted_slot_exists(category, slot)
            if not slot or type(self.get_crafted_category_slot) ~= "function" then
                return false
            end
            local ok, crafted = pcall(self.get_crafted_category_slot, self, category, slot)
            return ok and type(crafted) == "table"
        end

        for index = 1, HenchmenU37.MAX_PROFILES do
            local ok, loadout = pcall(self.henchman_loadout, self, index)
            if ok and type(loadout) == "table" then
                if loadout.primary_slot and not crafted_slot_exists("primaries", loadout.primary_slot) then
                    if type(self.set_henchman_weapon) == "function" then
                        self:set_henchman_weapon(index, "primaries", nil)
                    else
                        loadout.primary, loadout.primary_slot = nil, nil
                    end
                elseif loadout.primary and not _safe_factory_id(loadout.primary) then
                    loadout.primary, loadout.primary_slot = nil, nil
                    loadout.primary_blueprint_string, loadout.primary_texture_switches = nil, nil
                end

                if loadout.secondary_slot and not crafted_slot_exists("secondaries", loadout.secondary_slot) then
                    if type(self.set_henchman_weapon) == "function" then
                        self:set_henchman_weapon(index, "secondaries", nil)
                    else
                        loadout.secondary, loadout.secondary_slot = nil, nil
                    end
                elseif loadout.secondary and not _safe_factory_id(loadout.secondary) then
                    loadout.secondary, loadout.secondary_slot = nil, nil
                    loadout.secondary_blueprint_string, loadout.secondary_texture_switches = nil, nil
                end

                if loadout.mask_slot and not crafted_slot_exists("masks", loadout.mask_slot) then
                    if type(self.set_henchman_mask) == "function" then
                        self:set_henchman_mask(index, nil)
                    else
                        loadout.mask, loadout.mask_slot, loadout.mask_blueprint = _default_mask, nil, nil
                    end
                elseif loadout.mask and loadout.mask ~= _default_mask and not mask_definitions[loadout.mask] then
                    loadout.mask, loadout.mask_slot, loadout.mask_blueprint, loadout.mask_name = _default_mask, nil, nil, nil
                end

                if loadout.armor_variant and not armor_definitions[loadout.armor_variant] then
                    loadout.armor_variant = "level_1"
                end
                if loadout.skill and not skill_definitions[loadout.skill] then
                    loadout.skill = nil
                end
                if loadout.ability and not ability_definitions[loadout.ability] then
                    loadout.ability = nil
                end
            end
        end

        return true
    end
end


-- Crew Quiet reduces visibility in the shared concealment calculation. This
-- also covers peer/outfit-string checks instead of changing only the local HUD.
function BlackMarketManager:team_visibility_modifiers()
    return managers.player:upgrade_value("team", "crew_add_concealment", 0)
end

local _hu37_old_get_concealment = BlackMarketManager._get_concealment
function BlackMarketManager:_get_concealment(primary, secondary, armor, melee_weapon, modifier, ...)
    modifier = (modifier or 0) - self:team_visibility_modifiers()
    return _hu37_old_get_concealment(self, primary, secondary, armor, melee_weapon, modifier, ...)
end

-- Update 37.1 has no BlackMarketManager:get_mask_icon. Install this adapter
-- in the manager's own hook as well as the GUI compatibility layer so new
-- manager instances inherit it before CrewManagementGui can be opened.
local function _hu37_blackmarket_mask_icon_path(mask_id, character)
    local masks = tweak_data and tweak_data.blackmarket and tweak_data.blackmarket.masks or {}
    local icon_id = type(mask_id) == "string" and mask_id or "character_locked"

    if icon_id == "character_locked" and character and CriminalsManager
        and type(CriminalsManager.convert_old_to_new_character_workname) == "function" then
        local ok, character_name = pcall(CriminalsManager.convert_old_to_new_character_workname, character)
        local mapped = ok and character_name and masks.character_locked and masks.character_locked[character_name]
        -- U37.1 stores a unit resource path here, not a mask definition ID.
        if type(mapped) == "string" and type(masks[mapped]) == "table" then
            icon_id = mapped
        end
    end

    local data = masks[icon_id]
    if type(data) ~= "table" then
        icon_id = "character_locked"
        data = masks[icon_id]
    end
    local catalog = "guis/"
    if type(data) == "table" and data.texture_bundle_folder then
        catalog = catalog .. "dlcs/" .. tostring(data.texture_bundle_folder) .. "/"
    end
    return catalog .. "textures/pd2/blackmarket/icons/masks/" .. tostring(icon_id)
end

if type(BlackMarketManager.get_mask_icon) ~= "function" then
    function BlackMarketManager:get_mask_icon(mask_id, character)
        return _hu37_blackmarket_mask_icon_path(mask_id, character)
    end
end

Hooks:PostHook(BlackMarketManager, "init", "HenchmenU37_InstallMaskIconOnInstance", function(self)
    local ok, method = pcall(function() return self.get_mask_icon end)
    if not ok or type(method) ~= "function" then
        pcall(function()
            self.get_mask_icon = function(instance, mask_id, character)
                return _hu37_blackmarket_mask_icon_path(mask_id, character)
            end
        end)
    end
end)

