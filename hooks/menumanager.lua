-- Adds the Henchmen entry and routes its root node to the ported original
-- CrewManagementGui component. Legacy item nodes remain available as fallback.

HenchmenU37 = HenchmenU37 or {}
HenchmenU37.current_profile = HenchmenU37.current_profile or 1

-- Classic BLT builds do not consistently process mod.txt localization arrays.
-- Load our EN catalog once per live localization manager, then its RU overlay.
local hu37_mod_path = ModPath
function HenchmenU37.ensure_localization(localization)
    localization = localization or (managers and managers.localization)
    if not localization or type(hu37_mod_path) ~= "string" then return false end
    if HenchmenU37._localization_loaded_for == localization then return true end
    local language = SystemInfo and SystemInfo:language()
    local russian = language and language:key() == Idstring("russian"):key()
    local function load_file(file)
        local path = hu37_mod_path .. "loc/" .. file .. ".txt"
        if type(localization.load_localization_file) == "function" then
            local ok, result = pcall(localization.load_localization_file, localization, path)
            if ok and result ~= false then return true end
        end
        if type(localization.add_localized_strings) == "function" and json and json.decode then
            local f = io.open(path, "r")
            if f then
                local content = f:read("*all")
                f:close()
                local ok, strings = pcall(json.decode, content)
                if ok and type(strings) == "table" then
                    return pcall(localization.add_localized_strings, localization, strings)
                end
            end
        end
        return false
    end
    local ok = load_file("english")
    if russian then ok = load_file("russian") and ok end
    if ok then HenchmenU37._localization_loaded_for = localization end
    return ok
end
if Hooks and type(Hooks.Add) == "function" then
    Hooks:Add("LocalizationManagerPostInit", "HenchmenU37_LoadLocalization", function(loc)
        HenchmenU37.ensure_localization(loc)
    end)
end

local ROOT_NODE = "henchmen_u37"
local PROFILE_NODE = "henchmen_u37_profiles"
local APPEARANCE_NODE = "henchmen_u37_appearance"
local EQUIPMENT_NODE = "henchmen_u37_equipment"
local TEAM_NODE = "henchmen_u37_team"
local CHARACTER_NODE = "henchmen_u37_characters"
local PRIMARY_NODE = "henchmen_u37_primary"
local SECONDARY_NODE = "henchmen_u37_secondary"
local MASK_NODE = "henchmen_u37_masks"
local SKILL_NODE = "henchmen_u37_skills"
local ABILITY_NODE = "henchmen_u37_abilities"
local ARMOR_NODE = "henchmen_u37_armor"
local PRIMARY_PART_TYPES_NODE = "henchmen_u37_primary_part_types"
local SECONDARY_PART_TYPES_NODE = "henchmen_u37_secondary_part_types"
local INTERNAL_PART_TYPES = {foregrip_ext = true, stock_adapter = true, sight_special = true, extra = true}

local function _new_item(node, name, text, callback_name, extra)
    local data = {
        _meta = "item",
        name = name,
        text_id = text,
        localize = false,
        callback = callback_name
    }

    for key, value in pairs(extra or {}) do
        data[key] = value
    end

    local item = CoreMenuItem.Item:new(data)
    node:add_item(item)
    return item
end

local function _crew_component_available()
    return HenchmenU37._crew_management_gui_ported == true
end

local function _get_or_create_node(menu, name, title)
    local node = menu.data._nodes[name]
    local crew_root = name == ROOT_NODE and _crew_component_available()
    if not node then
        local parameters = {
            name = name,
            topic_id = title,
            align = "mid"
        }
        if crew_root then
            -- Native U37 supports both of these: hidden rows and the entire
            -- item parent. Do not borrow/hide the previous main node's GUI.
            parameters.menu_components = "crew_management"
            parameters.gui_class = "MenuNodeHiddenGui"
            parameters.no_item_parent = true
            parameters.hide_bg = true
            parameters.back_callback = "henchmen_u37_close_crew"
        end
        node = CoreMenuNode.MenuNode:new(parameters)
        node:set_callback_handler(menu.callback_handler)
        menu.data._nodes[name] = node
    else
        node:clean_items()
        node._selected_item = nil
    end
    return node
end

local function _is_error_label(value)
    return type(value) ~= "string" or value == "" or string.sub(value, 1, 7) == "ERROR: "
end

local function _humanize_id(value)
    local text = tostring(value or "")
    text = string.gsub(text, "^bm_wp_", "")
    text = string.gsub(text, "^wpn_fps_", "")
    text = string.gsub(text, "^wp_", "")
    text = string.gsub(text, "^upg_", "")
    text = string.gsub(text, "_npc$", "")
    text = string.gsub(text, "_", " ")
    text = string.gsub(text, "(%a)([%w']*)", function(first, rest)
        return string.upper(first) .. string.lower(rest)
    end)
    return text ~= "" and text or "-"
end

local function _safe_text(string_id, fallback)
    if type(string_id) ~= "string" or string_id == "" or not managers.localization then
        if fallback == false then
            return nil
        end
        return fallback or "-"
    end

    local localization = managers.localization
    local exists = false
    if localization.exists then
        local ok, result = pcall(function()
            return localization:exists(string_id)
        end)
        exists = ok and result == true
    end

    if exists then
        local ok, result = pcall(function()
            return localization:text(string_id)
        end)
        if ok and not _is_error_label(result) then
            return result
        end
    end

    if fallback == false then
        return nil
    end
    return fallback or _humanize_id(string_id)
end

local function _weapon_name(category, slot, crafted)
    local ok, name = pcall(function()
        return managers.blackmarket:get_weapon_name_by_category_slot(category, slot)
    end)
    if ok and not _is_error_label(name) then
        return name
    end

    local weapon_id = crafted and crafted.weapon_id
    if not weapon_id and crafted and crafted.factory_id and managers.weapon_factory then
        local id_ok, result = pcall(function()
            return managers.weapon_factory:get_weapon_id_by_factory_id(crafted.factory_id)
        end)
        weapon_id = id_ok and result or nil
    end
    local weapon_data = weapon_id and tweak_data.weapon[weapon_id]
    if weapon_data and weapon_data.name_id then
        return _safe_text(weapon_data.name_id, _safe_text("hu37_unknown_weapon", "Unknown weapon"))
    end
    return _safe_text("hu37_unknown_weapon", "Unknown weapon")
end

local function _character_name(workname)
    for _, character in ipairs(tweak_data.criminals.characters or {}) do
        if character.name == workname then
            local ai_id = character.static_data and character.static_data.ai_character_id
            local data = ai_id and tweak_data.blackmarket.characters[ai_id]
            if data and data.name_id then
                return _safe_text(data.name_id, _humanize_id(workname))
            end
        end
    end
    return _humanize_id(workname)
end

local function _part_name(factory_id, blueprint, part_id)
    local factory_manager = managers.weapon_factory
    if factory_manager and factory_manager.get_part_name_by_part_id_from_weapon then
        local ok, name = pcall(function()
            return factory_manager:get_part_name_by_part_id_from_weapon(part_id, factory_id, blueprint)
        end)
        if ok and not _is_error_label(name) then
            return name
        end
    end

    local part_data = tweak_data.weapon.factory.parts[part_id]
    if factory_manager and factory_manager._part_data then
        local ok, overridden = pcall(function()
            return factory_manager:_part_data(part_id, factory_id, factory_manager:_get_override_parts(factory_id, blueprint))
        end)
        if ok and type(overridden) == "table" then
            part_data = overridden
        end
    end

    local blackmarket_data = tweak_data.blackmarket and tweak_data.blackmarket.weapon_mods and tweak_data.blackmarket.weapon_mods[part_id]
    local name = _safe_text(part_data and part_data.name_id, false)
    if name then
        return name
    end
    name = _safe_text(blackmarket_data and blackmarket_data.name_id, false)
    if name then
        return name
    end

    return _safe_text("hu37_unknown_part", "Unknown attachment")
end

local function _part_type_name(part_type)
    return _safe_text("bm_menu_" .. tostring(part_type), _humanize_id(part_type))
end

local function _with_selected(name, selected)
    if selected then
        return tostring(name) .. "  [" .. _safe_text("hu37_selected", "Selected") .. "]"
    end
    return tostring(name)
end

local function _refresh_nodes(menu)
    HenchmenU37.ensure_localization()
    -- The native menu stack requires a selected row, but actual Crew GUI has
    -- its own BACK button and all equipment/skill choices. The hidden row
    -- prevents nil item accesses without exposing duplicate legacy options.
    if _crew_component_available() then
        local root = _get_or_create_node(menu, ROOT_NODE, "menu_crew_management")
        _new_item(root, "hu37_native_placeholder", _safe_text("menu_crew_management", "Crew Management"), nil, {last_item = true, enabled = false})
        return
    end
    local bm = managers.blackmarket
    HenchmenU37.current_profile = bm:selected_henchmen_profile()
    local profile = HenchmenU37.current_profile
    local loadout = bm:henchman_loadout(profile)
    local selected_character = bm:preferred_henchmen(profile)
    local preferred = selected_character and _character_name(selected_character) or _safe_text("hu37_auto_character", "Automatic character")
    local fighter_name = _safe_text("hu37_fighter_" .. tostring(profile), "Fighter " .. tostring(profile))

    -- Keep the landing page deliberately short. Editing is split into clear
    -- sections instead of exposing every setting in one unstructured list.
    local root = _get_or_create_node(menu, ROOT_NODE, "menu_henchmen_u37_title")
    _new_item(root, "hu37_profile_entry", _safe_text("hu37_editing_fighter", "Editing fighter") .. ": " .. fighter_name .. " - " .. preferred, "henchmen_u37_open_profiles")
    _new_item(root, "hu37_appearance_entry", _safe_text("hu37_section_appearance", "Appearance"), "henchmen_u37_open_appearance")
    _new_item(root, "hu37_equipment_entry", _safe_text("hu37_section_equipment", "Weapons"), "henchmen_u37_open_equipment")
    _new_item(root, "hu37_team_entry", _safe_text("hu37_section_team", "Team skills"), "henchmen_u37_open_team")
    _new_item(root, "hu37_back", managers.localization:text("menu_back"), nil, {back = true, last_item = true})

    local profiles = _get_or_create_node(menu, PROFILE_NODE, "hu37_choose_fighter")
    for index = 1, HenchmenU37.MAX_PROFILES do
        local character = bm:preferred_henchmen(index)
        local character_label = character and _character_name(character) or _safe_text("hu37_auto_character", "Automatic character")
        local fighter_label = _safe_text("hu37_fighter_" .. tostring(index), "Fighter " .. tostring(index))
        local label = _with_selected(fighter_label .. " - " .. character_label, index == profile)
        _new_item(profiles, "hu37_profile_" .. tostring(index), label, "henchmen_u37_set_profile", {hu37_profile = index})
    end
    _new_item(profiles, "hu37_profiles_back", managers.localization:text("menu_back"), nil, {back = true, last_item = true})

    local appearance = _get_or_create_node(menu, APPEARANCE_NODE, "hu37_section_appearance")
    local mask_name = not _is_error_label(loadout.mask_name) and loadout.mask_name or nil
    if not mask_name and loadout.mask_slot then
        local ok, value = pcall(function()
            return bm:get_mask_name_by_category_slot("masks", loadout.mask_slot)
        end)
        if ok and not _is_error_label(value) then
            mask_name = value
        end
    end
    mask_name = mask_name or _safe_text("hu37_default_mask", "Character default mask")

    local armor_id = loadout.armor_variant or "level_1"
    local armor_data = tweak_data.blackmarket.armors and tweak_data.blackmarket.armors[armor_id]
    local armor_name = armor_data and armor_data.name_id and _safe_text(armor_data.name_id, _safe_text("hu37_unknown_armor", "Unknown armor")) or _safe_text("hu37_unknown_armor", "Unknown armor")
    _new_item(appearance, "hu37_character", _safe_text("hu37_character", "Character") .. ": " .. tostring(preferred), "henchmen_u37_open_characters")
    _new_item(appearance, "hu37_mask", _safe_text("hu37_mask", "Mask") .. ": " .. tostring(mask_name), "henchmen_u37_open_masks")
    _new_item(appearance, "hu37_armor", _safe_text("hu37_armor_variant", "Armor model") .. ": " .. tostring(armor_name), "henchmen_u37_open_armor")
    _new_item(appearance, "hu37_appearance_back", managers.localization:text("menu_back"), nil, {back = true, last_item = true})

    local equipment = _get_or_create_node(menu, EQUIPMENT_NODE, "hu37_section_equipment")
    local primary_name = not _is_error_label(loadout.primary_name) and loadout.primary_name or (loadout.primary_slot and _weapon_name("primaries", loadout.primary_slot, bm:get_crafted_category_slot("primaries", loadout.primary_slot))) or _safe_text("hu37_default_weapon", "Default AI weapon")
    local secondary_name = not _is_error_label(loadout.secondary_name) and loadout.secondary_name or (loadout.secondary_slot and _weapon_name("secondaries", loadout.secondary_slot, bm:get_crafted_category_slot("secondaries", loadout.secondary_slot))) or _safe_text("hu37_default_weapon", "Default AI weapon")
    _new_item(equipment, "hu37_primary", _safe_text("hu37_primary", "Primary weapon") .. ": " .. tostring(primary_name), "henchmen_u37_open_primary")
    _new_item(equipment, "hu37_primary_mods", _safe_text("hu37_primary_mods", "Primary attachments"), "henchmen_u37_open_weapon_part_types", {hu37_category = "primaries"})
    if loadout.primary then
        _new_item(equipment, "hu37_clear_primary", _safe_text("hu37_clear_primary", "Use default AI primary"), "henchmen_u37_clear_primary")
    end
    _new_item(equipment, "hu37_secondary", _safe_text("hu37_secondary", "Secondary weapon") .. ": " .. tostring(secondary_name), "henchmen_u37_open_secondary")
    _new_item(equipment, "hu37_secondary_mods", _safe_text("hu37_secondary_mods", "Secondary attachments"), "henchmen_u37_open_weapon_part_types", {hu37_category = "secondaries"})
    if loadout.secondary then
        _new_item(equipment, "hu37_clear_secondary", _safe_text("hu37_clear_secondary", "Use default AI secondary"), "henchmen_u37_clear_secondary")
    end
    _new_item(equipment, "hu37_equipment_back", managers.localization:text("menu_back"), nil, {back = true, last_item = true})

    local team = _get_or_create_node(menu, TEAM_NODE, "hu37_section_team")
    local ability_definitions = tweak_data.upgrades and tweak_data.upgrades.crew_ability_definitions or {}
    local ability_name = _safe_text("hu37_no_ability", "No crew ability")
    if loadout.ability then
        local definition = ability_definitions[loadout.ability]
        ability_name = definition and _safe_text(definition.name_id, _safe_text("hu37_unknown_ability", "Unknown ability")) or _safe_text("hu37_unknown_ability", "Unknown ability")
    end
    local skill_definitions = tweak_data.upgrades and tweak_data.upgrades.crew_skill_definitions or {}
    local skill_name = _safe_text("hu37_no_skill", "No crew skill")
    if loadout.skill then
        local definition = skill_definitions[loadout.skill]
        skill_name = definition and _safe_text(definition.name_id, _safe_text("hu37_unknown_skill", "Unknown skill")) or _safe_text("hu37_unknown_skill", "Unknown skill")
    end
    _new_item(team, "hu37_skill", _safe_text("hu37_skill", "Crew skill") .. ": " .. tostring(skill_name), "henchmen_u37_open_skills")
    _new_item(team, "hu37_ability", _safe_text("hu37_ability", "Crew ability") .. ": " .. tostring(ability_name), "henchmen_u37_open_abilities")
    _new_item(team, "hu37_team_back", managers.localization:text("menu_back"), nil, {back = true, last_item = true})

    local characters = _get_or_create_node(menu, CHARACTER_NODE, "hu37_choose_character")
    _new_item(characters, "hu37_character_auto", _safe_text("hu37_auto_character", "Automatic character"), "henchmen_u37_set_character", {hu37_character = ""})
    local character_definitions = tweak_data.criminals and tweak_data.criminals.characters or {}
    for _, character in ipairs(character_definitions) do
        local id = character.name
        local ai_data = character.static_data and tweak_data.blackmarket.characters[character.static_data.ai_character_id]
        if id and ai_data then
            local display_name = ai_data.name_id and _safe_text(ai_data.name_id, _humanize_id(id)) or _humanize_id(id)
            _new_item(characters, "hu37_character_" .. id, tostring(display_name), "henchmen_u37_set_character", {hu37_character = id})
        end
    end
    _new_item(characters, "hu37_character_back", managers.localization:text("menu_back"), nil, {back = true, last_item = true})

    local function build_weapon_node(node_name, title, category)
        local node = _get_or_create_node(menu, node_name, title)
        local crafted_category = bm:get_crafted_category(category) or {}
        local slots = {}
        for slot, crafted in pairs(crafted_category) do
            if type(crafted) == "table" and crafted.factory_id and crafted.blueprint then
                table.insert(slots, tonumber(slot) or slot)
            end
        end
        local selected_slot
        if category == "primaries" then
            selected_slot = loadout.primary_slot
        else
            selected_slot = loadout.secondary_slot
        end
        _new_item(node, node_name .. "_none", _with_selected(_safe_text("hu37_default_weapon", "Default AI weapon"), not selected_slot), "henchmen_u37_set_weapon", {hu37_category = category, hu37_slot = 0})
        local weapon_options = {}
        for _, slot in ipairs(slots) do
            local crafted = bm:get_crafted_category_slot(category, slot)
            local npc_factory_id = crafted and crafted.factory_id and crafted.factory_id .. "_npc"
            if npc_factory_id and tweak_data.weapon.factory[npc_factory_id] then
                table.insert(weapon_options, {slot = slot, name = _weapon_name(category, slot, crafted)})
            end
        end
        table.sort(weapon_options, function(a, b) return a.name < b.name end)
        for _, option in ipairs(weapon_options) do
            _new_item(node, node_name .. "_weapon_" .. tostring(option.slot), _with_selected(option.name, tonumber(selected_slot) == tonumber(option.slot)), "henchmen_u37_set_weapon", {hu37_category = category, hu37_slot = option.slot})
        end
        _new_item(node, node_name .. "_back", managers.localization:text("menu_back"), nil, {back = true, last_item = true})
    end

    build_weapon_node(PRIMARY_NODE, "menu_henchmen_u37_primary", "primaries")
    build_weapon_node(SECONDARY_NODE, "menu_henchmen_u37_secondary", "secondaries")

    local masks = _get_or_create_node(menu, MASK_NODE, "menu_henchmen_u37_masks")
    _new_item(masks, "hu37_mask_default", _with_selected(_safe_text("hu37_default_mask", "Character default mask"), not loadout.mask), "henchmen_u37_set_mask", {hu37_mask_slot = 0})
    local crafted_masks = bm:get_crafted_category("masks") or {}
    local mask_options = {}
    for slot, crafted in pairs(crafted_masks) do
        if type(crafted) == "table" and crafted.mask_id and crafted.blueprint and bm:is_mask_slot_unlocked(slot) then
            local mask_name_ok, name = pcall(function()
                return bm:get_mask_name_by_category_slot("masks", slot)
            end)
            if not mask_name_ok or _is_error_label(name) then
                local mask_data = tweak_data.blackmarket.masks[crafted.mask_id]
                name = mask_data and mask_data.name_id and _safe_text(mask_data.name_id, _safe_text("hu37_unknown_mask", "Unknown mask")) or _safe_text("hu37_unknown_mask", "Unknown mask")
            end
            table.insert(mask_options, {slot = tonumber(slot) or slot, name = tostring(name)})
        end
    end
    table.sort(mask_options, function(a, b) return a.name < b.name end)
    for _, option in ipairs(mask_options) do
        _new_item(masks, "hu37_mask_" .. tostring(option.slot), _with_selected(option.name, tonumber(loadout.mask_slot) == tonumber(option.slot)), "henchmen_u37_set_mask", {hu37_mask_slot = option.slot})
    end
    _new_item(masks, "hu37_mask_back", managers.localization:text("menu_back"), nil, {back = true, last_item = true})

    local armors = _get_or_create_node(menu, ARMOR_NODE, "hu37_armor_variant")
    local armor_options = {}
    for armor_id, armor_data in pairs(tweak_data.blackmarket.armors or {}) do
        if armor_data and armor_data.sequence and armor_data.name_id then
            local armor_name = _safe_text(armor_data.name_id, _safe_text("hu37_unknown_armor", "Unknown armor"))
            table.insert(armor_options, {id = armor_id, name = armor_name})
        end
    end
    table.sort(armor_options, function(a, b) return a.name < b.name end)
    for _, option in ipairs(armor_options) do
        _new_item(armors, "hu37_armor_" .. option.id, _with_selected(option.name, (loadout.armor_variant or "level_1") == option.id), "henchmen_u37_set_armor", {hu37_armor = option.id})
    end
    _new_item(armors, "hu37_armor_back", managers.localization:text("menu_back"), nil, {back = true, last_item = true})

    local function build_weapon_part_nodes(category, part_types_node_name, menu_label)
        local factory_id, blueprint, parts_by_type = bm:henchman_weapon_mod_data(profile, category)
        local type_node = _get_or_create_node(menu, part_types_node_name, menu_label)

        if not factory_id then
            _new_item(type_node, part_types_node_name .. "_missing", _safe_text("hu37_no_weapon_for_mods", "Select a weapon first."), nil)
        else
            local factory_data = tweak_data.weapon.factory[factory_id]
            local type_names = {}
            for part_type, parts in pairs(parts_by_type or {}) do
                if type(part_type) == "string" and type(parts) == "table" and #parts > 0 and not INTERNAL_PART_TYPES[part_type] then
                    table.insert(type_names, part_type)
                end
            end
            table.sort(type_names, function(a, b)
                return _part_type_name(a) < _part_type_name(b)
            end)

            for _, part_type in ipairs(type_names) do
                local current_part
                for _, part_id in ipairs(blueprint or {}) do
                    local part_data = tweak_data.weapon.factory.parts[part_id]
                    if part_data and part_data.type == part_type then
                        current_part = part_id
                        break
                    end
                end
                local current_name = current_part and _part_name(factory_id, blueprint, current_part) or _safe_text("hu37_default_part", "Default part")
                local type_label = _part_type_name(part_type)
                local type_node_id = part_types_node_name .. "_type_" .. string.gsub(part_type, "[^%w_]", "_")
                _new_item(type_node, "hu37_part_type_" .. category .. "_" .. part_type, type_label .. ": " .. tostring(current_name), "henchmen_u37_open_weapon_part_options", {
                    hu37_category = category,
                    hu37_part_type = part_type,
                    hu37_part_node = type_node_id
                })

                local options = _get_or_create_node(menu, type_node_id, "hu37_weapon_modifications")
                local selected_none = current_part == nil
                if table.contains(factory_data.optional_types or {}, part_type) then
                    _new_item(options, type_node_id .. "_none", _with_selected(_safe_text("hu37_default_part", "Remove optional part"), selected_none), "henchmen_u37_set_weapon_part", {
                        hu37_category = category,
                        hu37_part_type = part_type,
                        hu37_part_id = ""
                    })
                end

                local sorted_parts = {}
                for _, part_id in ipairs(parts_by_type[part_type]) do
                    if type(part_id) == "string"
                        and tweak_data.weapon.factory.parts[part_id]
                        and HenchmenU37.weapon_part_is_available(bm, part_id, blueprint) then
                        table.insert(sorted_parts, {id = part_id, name = _part_name(factory_id, blueprint, part_id)})
                    end
                end
                table.sort(sorted_parts, function(a, b)
                    return a.name < b.name
                end)
                for _, part in ipairs(sorted_parts) do
                    _new_item(options, type_node_id .. "_part_" .. part.id, _with_selected(part.name, part.id == current_part), "henchmen_u37_set_weapon_part", {
                        hu37_category = category,
                        hu37_part_type = part_type,
                        hu37_part_id = part.id
                    })
                end
                _new_item(options, type_node_id .. "_back", managers.localization:text("menu_back"), nil, {back = true, last_item = true})
            end
        end

        _new_item(type_node, part_types_node_name .. "_back", managers.localization:text("menu_back"), nil, {back = true, last_item = true})
    end

    build_weapon_part_nodes("primaries", PRIMARY_PART_TYPES_NODE, "hu37_primary_mods")
    build_weapon_part_nodes("secondaries", SECONDARY_PART_TYPES_NODE, "hu37_secondary_mods")

    local skills = _get_or_create_node(menu, SKILL_NODE, "hu37_skill")
    _new_item(skills, "hu37_skill_none", _with_selected(_safe_text("hu37_no_skill", "No crew skill"), not loadout.skill), "henchmen_u37_set_skill", {hu37_skill = ""})
    local skill_options = {}
    for skill_id, definition in pairs(skill_definitions) do
        if definition and definition.name_id then
            table.insert(skill_options, {id = skill_id, name = _safe_text(definition.name_id, _safe_text("hu37_unknown_skill", "Unknown skill"))})
        end
    end
    table.sort(skill_options, function(a, b) return a.name < b.name end)
    for _, option in ipairs(skill_options) do
        _new_item(skills, "hu37_skill_" .. option.id, _with_selected(option.name, option.id == loadout.skill), "henchmen_u37_set_skill", {hu37_skill = option.id})
    end
    _new_item(skills, "hu37_skill_back", managers.localization:text("menu_back"), nil, {back = true, last_item = true})

    local abilities = _get_or_create_node(menu, ABILITY_NODE, "hu37_ability")
    _new_item(abilities, "hu37_ability_none", _with_selected(_safe_text("hu37_no_ability", "No crew ability"), not loadout.ability), "henchmen_u37_set_ability", {hu37_ability = ""})
    local ability_options = {}
    for ability_id, definition in pairs(ability_definitions) do
        if definition and definition.name_id then
            table.insert(ability_options, {id = ability_id, name = _safe_text(definition.name_id, _safe_text("hu37_unknown_ability", "Unknown ability"))})
        end
    end
    table.sort(ability_options, function(a, b) return a.name < b.name end)
    for _, option in ipairs(ability_options) do
        _new_item(abilities, "hu37_ability_" .. option.id, _with_selected(option.name, option.id == loadout.ability), "henchmen_u37_set_ability", {hu37_ability = option.id})
    end
    _new_item(abilities, "hu37_ability_back", managers.localization:text("menu_back"), nil, {back = true, last_item = true})
end


local function _refresh_profile_panel()
    if managers.menu_component and managers.menu_component.refresh_henchmen_u37_gui then
        managers.menu_component:refresh_henchmen_u37_gui()
    end
end

local function _refresh_profile_preview(index)
    if managers.menu_scene and managers.menu_scene._hu37_preview_active and managers.menu_scene.set_henchmen_profile_preview then
        managers.menu_scene:set_henchmen_profile_preview(index or HenchmenU37.current_profile)
    end
    _refresh_profile_panel()
end

local function _refresh_current_node()
    if not managers.menu then
        return
    end
    local active_menu = managers.menu:active_menu()
    local logic = active_menu and active_menu.logic
    local selected_node = logic and logic:selected_node()
    if selected_node then
        logic:refresh_node(selected_node:parameters().name, true)
    end
end

function MenuCallbackHandler:henchmen_u37_open()
    local menu = managers.menu and managers.menu:get_menu("menu_main")
    if not menu or not menu.data then
        return
    end

    _refresh_nodes(menu)
    managers.menu:open_node(ROOT_NODE)
end

function MenuCallbackHandler:henchmen_u37_set_profile(item)
    HenchmenU37.current_profile = managers.blackmarket:set_selected_henchmen_profile(tonumber(item:parameter("hu37_profile")) or 1)
    _refresh_profile_panel()
    managers.menu:back()
    self:henchmen_u37_open_refresh()
end

function MenuCallbackHandler:henchmen_u37_open_refresh()
    local menu = managers.menu and managers.menu:get_menu("menu_main")
    if menu then
        _refresh_nodes(menu)
        _refresh_current_node()
    end
end

function MenuCallbackHandler:henchmen_u37_open_profiles()
    managers.menu:open_node(PROFILE_NODE)
end

function MenuCallbackHandler:henchmen_u37_open_appearance()
    managers.menu:open_node(APPEARANCE_NODE)
end

function MenuCallbackHandler:henchmen_u37_open_equipment()
    managers.menu:open_node(EQUIPMENT_NODE)
end

function MenuCallbackHandler:henchmen_u37_open_team()
    managers.menu:open_node(TEAM_NODE)
end

function MenuCallbackHandler:henchmen_u37_open_characters()
    managers.menu:open_node(CHARACTER_NODE)
end

function MenuCallbackHandler:henchmen_u37_open_primary()
    managers.menu:open_node(PRIMARY_NODE)
end

function MenuCallbackHandler:henchmen_u37_open_secondary()
    managers.menu:open_node(SECONDARY_NODE)
end

function MenuCallbackHandler:henchmen_u37_open_weapon_part_types(item)
    local category = item and item:parameter("hu37_category")
    local menu = managers.menu and managers.menu:get_menu("menu_main")
    if menu then
        _refresh_nodes(menu)
    end
    managers.menu:open_node(category == "secondaries" and SECONDARY_PART_TYPES_NODE or PRIMARY_PART_TYPES_NODE)
end

function MenuCallbackHandler:henchmen_u37_open_weapon_part_options(item)
    local node_name = item and item:parameter("hu37_part_node")
    if type(node_name) == "string" and node_name ~= "" then
        managers.menu:open_node(node_name)
    end
end

function MenuCallbackHandler:henchmen_u37_set_weapon_part(item)
    local category = item:parameter("hu37_category")
    local part_type = item:parameter("hu37_part_type")
    local part_id = item:parameter("hu37_part_id")
    local success, reason = managers.blackmarket:set_henchman_weapon_part(
        HenchmenU37.current_profile,
        category,
        part_type,
        part_id ~= "" and part_id or nil
    )
    if not success then
        Application:error("[HenchmenU37] Could not change weapon part", category, part_type, part_id, reason)
    end
    _refresh_profile_preview(HenchmenU37.current_profile)

    local menu = managers.menu and managers.menu:get_menu("menu_main")
    if menu then
        _refresh_nodes(menu)
    end
    managers.menu:back()
end

function MenuCallbackHandler:henchmen_u37_open_abilities()
    local menu = managers.menu and managers.menu:get_menu("menu_main")
    if menu then
        _refresh_nodes(menu)
    end
    managers.menu:open_node(ABILITY_NODE)
end

function MenuCallbackHandler:henchmen_u37_set_ability(item)
    local ability_id = item:parameter("hu37_ability")
    local success, reason = managers.blackmarket:set_henchman_ability(HenchmenU37.current_profile, ability_id ~= "" and ability_id or nil)
    if not success then
        Application:error("[HenchmenU37] Could not set crew ability", ability_id, reason)
    end
    _refresh_profile_panel()
    managers.menu:back()
    self:henchmen_u37_open_refresh()
end

function MenuCallbackHandler:henchmen_u37_open_armor()
    local menu = managers.menu and managers.menu:get_menu("menu_main")
    if menu then
        _refresh_nodes(menu)
    end
    managers.menu:open_node(ARMOR_NODE)
end

function MenuCallbackHandler:henchmen_u37_set_armor(item)
    local armor_id = item:parameter("hu37_armor")
    local success, reason = managers.blackmarket:set_henchman_armor_variant(HenchmenU37.current_profile, armor_id)
    if not success then
        Application:error("[HenchmenU37] Could not set armor model", armor_id, reason)
    end
    _refresh_profile_preview(HenchmenU37.current_profile)
    managers.menu:back()
    self:henchmen_u37_open_refresh()
end

function MenuCallbackHandler:henchmen_u37_open_skills()
    local menu = managers.menu and managers.menu:get_menu("menu_main")
    if menu then
        _refresh_nodes(menu)
    end
    managers.menu:open_node(SKILL_NODE)
end

function MenuCallbackHandler:henchmen_u37_set_skill(item)
    local skill_id = item:parameter("hu37_skill")
    local success, reason = managers.blackmarket:set_henchman_skill(HenchmenU37.current_profile, skill_id ~= "" and skill_id or nil)
    if not success then
        Application:error("[HenchmenU37] Could not set crew skill", skill_id, reason)
    end
    _refresh_profile_panel()
    managers.menu:back()
    self:henchmen_u37_open_refresh()
end

function MenuCallbackHandler:henchmen_u37_open_masks()
    local menu = managers.menu and managers.menu:get_menu("menu_main")
    if menu then
        _refresh_nodes(menu)
    end
    managers.menu:open_node(MASK_NODE)
end

function MenuCallbackHandler:henchmen_u37_set_character(item)
    local character = item:parameter("hu37_character")
    managers.blackmarket:set_preferred_henchmen(HenchmenU37.current_profile, character ~= "" and character or nil)
    _refresh_profile_preview(HenchmenU37.current_profile)
    managers.menu:back()
    self:henchmen_u37_open_refresh()
end

function MenuCallbackHandler:henchmen_u37_set_weapon(item)
    local category = item:parameter("hu37_category")
    local slot = tonumber(item:parameter("hu37_slot"))
    local success, reason = managers.blackmarket:set_henchman_weapon(HenchmenU37.current_profile, category, slot ~= 0 and slot or nil)
    if not success then
        Application:error("[HenchmenU37] Could not set weapon", category, slot, reason)
    end
    _refresh_profile_preview(HenchmenU37.current_profile)
    managers.menu:back()
    self:henchmen_u37_open_refresh()
end

function MenuCallbackHandler:henchmen_u37_set_mask(item)
    local slot = tonumber(item:parameter("hu37_mask_slot"))
    local success, reason = managers.blackmarket:set_henchman_mask(HenchmenU37.current_profile, slot ~= 0 and slot or nil)
    if not success then
        Application:error("[HenchmenU37] Could not set mask", slot, reason)
    end
    _refresh_profile_preview(HenchmenU37.current_profile)
    managers.menu:back()
    self:henchmen_u37_open_refresh()
end

function MenuCallbackHandler:henchmen_u37_clear_primary()
    managers.blackmarket:set_henchman_weapon(HenchmenU37.current_profile, "primaries", nil)
    _refresh_profile_preview(HenchmenU37.current_profile)
    self:henchmen_u37_open_refresh()
end

function MenuCallbackHandler:henchmen_u37_clear_secondary()
    managers.blackmarket:set_henchman_weapon(HenchmenU37.current_profile, "secondaries", nil)
    _refresh_profile_preview(HenchmenU37.current_profile)
    self:henchmen_u37_open_refresh()
end

-- U37 CoreMenuLogic closes the previous component only when the destination
-- node defines menu_components. The root back callback covers a plain main
-- menu (or other mods' main nodes without that parameter) and is idempotent
-- with the component's native close path.
function MenuCallbackHandler:henchmen_u37_close_crew()
    local component = managers.menu_component
    if component then
        component._hu37_crew_inventory_active = false
        component._hu37_crew_inventory_pending = nil
        if component.close_crew_management_gui then component:close_crew_management_gui() end
    end
    return false
end

local function is_skills_entry(item)
    local p = item:parameters()
    local function matches(value)
        if type(value) ~= "string" then return false end
        local id = value:lower():gsub("[_%s%-]", "")
        return id == "skills" or id == "skilltree" or id == "skilltreemenu"
            or id == "menuskill" or id == "menuskills" or id == "menuskilltree"
            or id == "menuskilltreemenu" or id == "skilltreegui"
            or id == "skillstree" or id == "skilltreenew" or id == "menuskilltreenew"
    end
    return matches(p.name) or matches(p.text_id) or matches(p.next_node)
end

local function install_main_entry(main_node)
    local entry = main_node:item("henchmen_u37_entry")
    if entry then
        entry:parameters().text_id = "menu_crew_management"
        -- Reposition an existing entry only if it is not already correct.
        local rows = main_node:items()
        for i, item in ipairs(rows) do
            if item == entry then
                if i > 1 and is_skills_entry(rows[i - 1]) then return end
                table.remove(rows, i)
                break
            end
        end
    else
        entry = CoreMenuItem.Item:new({
            _meta = "item",
            name = "henchmen_u37_entry",
            text_id = "menu_crew_management",
            callback = "henchmen_u37_open"
        })
    end
    for i, item in ipairs(main_node:items()) do
        if is_skills_entry(item) then
            main_node:insert_item(entry, i + 1)
            return
        end
    end
    -- Nonstandard/modded menu without a Skills row: keep it accessible.
    main_node:add_item(entry)
end

Hooks:PostHook(MenuManager, "init", "HenchmenU37_AddMainMenuEntry", function(self, is_start_menu)
    if not is_start_menu then return end
    HenchmenU37.ensure_localization()
    local menu = self:get_menu("menu_main")
    local main_node = menu and menu.data and menu.data:get_node()
    if main_node then install_main_entry(main_node) end
end)
