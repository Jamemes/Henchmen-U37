-- Menu label regression harness. It builds the same native menu nodes as the
-- mod and verifies that user-facing strings never expose localization errors,
-- factory IDs or inventory slot indices.

local function contains(list, value)
    for _, item in ipairs(list or {}) do
        if item == value then return true end
    end
    return false
end

table.contains = contains
Hooks = {PostHook = function() end}
MenuManager = {}
MenuCallbackHandler = {}
CoreMenuItem = {Item = {}}
function CoreMenuItem.Item:new(data)
    local item = {data = data}
    function item:parameter(key) return self.data[key] end
    return item
end
CoreMenuNode = {MenuNode = {}}
function CoreMenuNode.MenuNode:new(parameters)
    local node = {items = {}, _parameters = parameters}
    function node:add_item(item) table.insert(self.items, item) end
    function node:clean_items() self.items = {} end
    function node:set_callback_handler(handler) self.callback_handler = handler end
    return node
end

local known_text = {
    menu_back = "Назад",
    menu_henchmen_u37_title = "БОЙЦЫ",
    menu_henchmen_u37_primary = "Основное оружие",
    menu_henchmen_u37_secondary = "Дополнительное оружие",
    menu_henchmen_u37_masks = "Маски",
    hu37_fighter_1 = "БОЕЦ 1", hu37_fighter_2 = "БОЕЦ 2", hu37_fighter_3 = "БОЕЦ 3",
    hu37_editing_fighter = "Настраивается", hu37_choose_fighter = "ВЫБОР БОЙЦА",
    hu37_section_appearance = "ВНЕШНИЙ ВИД", hu37_section_equipment = "ОРУЖИЕ",
    hu37_section_team = "НАВЫКИ И СПОСОБНОСТИ", hu37_auto_character = "Автоматический выбор",
    hu37_character = "Персонаж", hu37_mask = "Маска", hu37_default_mask = "Стандартная маска",
    hu37_armor_variant = "Модель брони", hu37_primary = "Основное оружие",
    hu37_secondary = "Дополнительное оружие", hu37_primary_mods = "Модификации основного оружия",
    hu37_secondary_mods = "Модификации дополнительного оружия", hu37_default_weapon = "Оружие ИИ по умолчанию",
    hu37_no_ability = "Без способности", hu37_no_skill = "Без навыка", hu37_skill = "Навык команды",
    hu37_ability = "Способность команды", hu37_selected = "УСТАНОВЛЕНО",
    hu37_default_part = "Стандартная деталь / снять", hu37_weapon_modifications = "МОДИФИКАЦИИ ОРУЖИЯ",
    hu37_no_weapon_for_mods = "Сначала выберите оружие", hu37_unknown_part = "Неизвестная модификация",
    hu37_unknown_mask = "Неизвестная маска", bm_menu_barrel = "Ствол"
}

managers = {
    localization = {
        exists = function(_, key) return known_text[key] ~= nil end,
        text = function(_, key) return known_text[key] or ("ERROR: " .. tostring(key)) end
    },
    menu = {}
}

local crafted_primary = {
    factory_id = "wpn_fps_ass_rifle_foo",
    weapon_id = "wpn_fps_ass_rifle_foo",
    blueprint = {"wp_part_unknown"},
    custom_name = nil
}
local crafted_mask = {mask_id = "mask_unknown", blueprint = {}}
local loadout = {
    primary = "wpn_fps_ass_rifle_foo_npc", primary_slot = 2, primary_name = "ERROR: bm_menu_missing_weapon",
    secondary = nil, secondary_slot = nil, secondary_name = nil,
    mask = "mask_unknown", mask_slot = 1, mask_name = "ERROR: missing_mask_name",
    armor_variant = "level_1", skill = "crew_skill_healthy", ability = "crew_ability_inspire"
}

local blackmarket = {
    selected_henchmen_profile = function() return 1 end,
    henchman_loadout = function() return loadout end,
    preferred_henchmen = function(_, index) return index == 1 and "dallas" or nil end,
    get_crafted_category = function(_, category)
        if category == "primaries" then return {[2] = crafted_primary} end
        if category == "masks" then return {[1] = crafted_mask} end
        return {}
    end,
    get_crafted_category_slot = function(_, category, slot)
        if category == "primaries" and tonumber(slot) == 2 then return crafted_primary end
        if category == "masks" and tonumber(slot) == 1 then return crafted_mask end
    end,
    get_weapon_name_by_category_slot = function() return "ERROR: bm_menu_missing_weapon" end,
    get_mask_name_by_category_slot = function() return "ERROR: bm_menu_missing_mask" end,
    is_mask_slot_unlocked = function() return true end,
    henchman_weapon_mod_data = function(_, index, category)
        if category == "primaries" then
            return "wpn_fps_ass_rifle_foo_npc", {"wp_part_unknown"}, {barrel = {"wp_part_unknown"}}
        end
        return nil, nil, nil, "weapon_not_selected"
    end
}
managers.blackmarket = blackmarket

local menu = {data = {_nodes = {}}, callback_handler = MenuCallbackHandler}
function menu.data:get_node() return self._nodes.henchmen_u37 end
function managers.menu:get_menu() return menu end
function managers.menu:open_node(name) self.opened_node = name end
function managers.menu:back() end

HenchmenU37 = {MAX_PROFILES = 3, weapon_part_is_available = function() return true end}

tweak_data = {
    criminals = {characters = {{name = "dallas", static_data = {ai_character_id = "dallas_ai"}}}},
    blackmarket = {
        characters = {dallas_ai = {name_id = "missing_dallas_name"}},
        masks = {mask_unknown = {name_id = "missing_mask_name"}},
        armors = {level_1 = {name_id = "hu37_armor_variant", sequence = "default"}},
        weapon_mods = {}
    },
    upgrades = {
        crew_skill_definitions = {crew_skill_healthy = {name_id = "missing_skill_name"}},
        crew_ability_definitions = {crew_ability_inspire = {name_id = "missing_ability_name"}}
    },
    weapon = {
        factory = {
            wpn_fps_ass_rifle_foo_npc = {optional_types = {"barrel"}},
            parts = {wp_part_unknown = {type = "barrel", name_id = "missing_part_name"}}
        }
    }
}

managers.weapon_factory = {
    get_part_name_by_part_id_from_weapon = function() return "ERROR: bm_wp_missing" end,
    _get_override_parts = function() return {} end,
    _part_data = function() return {type = "barrel", name_id = "missing_part_name"} end
}

-- The menu hook only registers callbacks here; opening the menu exercises its
-- real node construction and label formatting.
dofile("hooks/menumanager.lua")
MenuCallbackHandler:henchmen_u37_open()

local function labels(node_name)
    local node = menu.data._nodes[node_name]
    assert(node, "missing menu node: " .. node_name)
    local result = {}
    for _, item in ipairs(node.items) do
        table.insert(result, tostring(item.data.text_id or ""))
    end
    return table.concat(result, "\n")
end

local visible = table.concat({
    labels("henchmen_u37"), labels("henchmen_u37_profiles"),
    labels("henchmen_u37_appearance"), labels("henchmen_u37_equipment"),
    labels("henchmen_u37_team"), labels("henchmen_u37_primary"),
    labels("henchmen_u37_masks"), labels("henchmen_u37_primary_part_types"),
    labels("henchmen_u37_primary_part_types_type_barrel")
}, "\n")

assert(not string.find(visible, "ERROR:", 1, true), "localization error leaked into the menu")
assert(not string.find(visible, "Slot ", 1, true), "inventory slot index leaked into the menu")
assert(not string.find(visible, "wpn_fps_", 1, true), "weapon factory ID leaked into the menu")
assert(not string.find(visible, "wp_part_unknown", 1, true), "weapon part ID leaked into the menu")
assert(string.find(labels("henchmen_u37"), "ВНЕШНИЙ ВИД", 1, true), "appearance section is missing")
assert(string.find(labels("henchmen_u37"), "ОРУЖИЕ", 1, true), "equipment section is missing")
assert(string.find(labels("henchmen_u37"), "НАВЫКИ И СПОСОБНОСТИ", 1, true), "team section is missing")
assert(string.find(labels("henchmen_u37_primary_part_types"), "Ствол: Неизвестная модификация", 1, true), "attachment label should use readable fallback")

print("menu-label harness: PASS")
