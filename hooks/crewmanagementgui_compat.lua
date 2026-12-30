-- Conditional compatibility layer for the ported CrewManagementGui.
-- Every fallback is installed only when the target game version lacks it.
HenchmenU37 = HenchmenU37 or {}

local function _hu37_has_method(class_table, method_name)
    return type(class_table) == "table" and type(class_table[method_name]) == "function"
end

local function _hu37_localized(id, fallback)
    if id and managers.localization and managers.localization.exists then
        local ok, exists = pcall(function() return managers.localization:exists(id) end)
        if ok and exists then
            local text_ok, value = pcall(function() return managers.localization:text(id) end)
            if text_ok and type(value) == "string" and value ~= "" and string.sub(value, 1, 7) ~= "ERROR: " then
                return value
            end
        end
    end
    return fallback or tostring(id or "")
end

local function _hu37_character_texture(character)
    local workname = character
    if character and CriminalsManager and type(CriminalsManager.convert_old_to_new_character_workname) == "function" then
        local ok, converted = pcall(CriminalsManager.convert_old_to_new_character_workname, character)
        if ok and converted then workname = converted end
    end
    local characters = tweak_data.blackmarket.characters or {}
    local data = character and characters[character]
    if not data and workname then
        data = characters[workname] or (characters.locked and characters.locked[workname])
    end
    data = data or {}
    local catalog = "guis/"
    if data.texture_bundle_folder then
        catalog = catalog .. "dlcs/" .. tostring(data.texture_bundle_folder) .. "/"
    end
    return catalog .. "textures/pd2/blackmarket/icons/characters/" .. tostring(workname or character or "russian")
end

-- BlackMarketManager additions from newer versions. Existing native methods win.
local function _hu37_get_mask_icon_path(mask_id, character)
    if type(mask_id) ~= "string" or mask_id == "" then
        return nil
    end

    local blackmarket_tweak = tweak_data and tweak_data.blackmarket
    local masks = blackmarket_tweak and blackmarket_tweak.masks or {}
    local icon_id = mask_id

    -- Update 37.1 stores character_locked.<character> as a UNIT RESOURCE PATH,
    -- while newer games store a mask identifier there. Only use the mapped
    -- value when it is actually a key in the mask definition table.
    if character and mask_id == "character_locked" and CriminalsManager
        and type(CriminalsManager.convert_old_to_new_character_workname) == "function" then
        local ok, character_name = pcall(CriminalsManager.convert_old_to_new_character_workname, character)
        local locked_masks = masks.character_locked or {}
        local mapped_id = ok and character_name and locked_masks[character_name]
        if type(mapped_id) == "string" and type(masks[mapped_id]) == "table" then
            icon_id = mapped_id
        end
    end

    local data = masks[icon_id]
    if not data then
        return nil
    end

    local catalog = "guis/"
    if data.texture_bundle_folder then
        catalog = catalog .. "dlcs/" .. tostring(data.texture_bundle_folder) .. "/"
    end

    return catalog .. "textures/pd2/blackmarket/icons/masks/" .. tostring(icon_id)
end

HenchmenU37.get_mask_icon_path = _hu37_get_mask_icon_path

if type(BlackMarketManager) == "table" and not _hu37_has_method(BlackMarketManager, "get_mask_icon") then
    function BlackMarketManager:get_mask_icon(mask_id, character)
        return _hu37_get_mask_icon_path(mask_id, character)
    end
end

-- Some BLT/mod load orders leave the global class patched but give the live
-- manager instance a different __index table. Install only missing methods on
-- the actual instance immediately before the original GUI starts using it.
function HenchmenU37.call_crew_blackmarket_api(method_name, ...)
    local blackmarket = managers and managers.blackmarket
    if blackmarket then
        local lookup_ok, method = pcall(function() return blackmarket[method_name] end)
        if lookup_ok and type(method) == "function" then
            local call_ok, first, second, third = pcall(method, blackmarket, ...)
            if call_ok then return true, first, second, third end
        end
    end

    -- A class-level compatibility method can still be invoked directly when
    -- an engine-backed live instance does not expose its updated lookup chain.
    local class_method = BlackMarketManager and BlackMarketManager[method_name]
    if type(class_method) == "function" and blackmarket then
        local call_ok, first, second, third = pcall(class_method, blackmarket, ...)
        if call_ok then return true, first, second, third end
    end

    return false
end

function HenchmenU37.crew_blackmarket_boolean(method_name, ...)
    local ok, value = HenchmenU37.call_crew_blackmarket_api(method_name, ...)
    return ok and value == true or false
end

function HenchmenU37.ensure_crew_blackmarket_api(blackmarket)
    if blackmarket == nil then return false end

    local compatibility_methods = {
        "get_mask_icon", "get_character_icon", "get_weapon_icon_path",
        "is_weapon_category_allowed_for_crew", "is_crew_item_unlocked",
        "crafted_mask_unlocked", "verfify_crew_loadout",
        "henchman_armor_unlocked", "henchman_weapon_unlocked"
    }

    for _, method_name in ipairs(compatibility_methods) do
        local lookup_ok, method = pcall(function() return blackmarket[method_name] end)
        if not lookup_ok or type(method) ~= "function" then
            local class_lookup_ok, class_method = pcall(function() return BlackMarketManager and BlackMarketManager[method_name] end)
            if (not class_lookup_ok or type(class_method) ~= "function") and method_name == "get_mask_icon" then
                class_method = function(self, mask_id, character)
                    return _hu37_get_mask_icon_path(mask_id, character)
                end
            end
            if class_lookup_ok and type(class_method) == "function" then
                pcall(function() blackmarket[method_name] = class_method end)
            elseif method_name == "get_mask_icon" then
                pcall(function()
                    blackmarket[method_name] = function(self, mask_id, character)
                        return _hu37_get_mask_icon_path(mask_id, character)
                    end
                end)
            end
        end
    end

    -- The GUI's call_crew_blackmarket_api helper remains a fallback when the
    -- instance is a proxy that rejects method assignment.
    return true
end
if type(BlackMarketManager) == "table" and not _hu37_has_method(BlackMarketManager, "get_character_icon") then
    function BlackMarketManager:get_character_icon(character)
        return _hu37_character_texture(character)
    end
end

if type(BlackMarketManager) == "table" and not _hu37_has_method(BlackMarketManager, "get_weapon_icon_path") then
    function BlackMarketManager:get_weapon_icon_path(weapon_id, cosmetics)
        local weapon_tweak = weapon_id and tweak_data.weapon[weapon_id]
        local akimbo_gui_data = weapon_tweak and weapon_tweak.akimbo_gui_data
        local use_cosmetics = cosmetics and cosmetics.id and cosmetics.id ~= "nil" or false
        local weapon_skins = tweak_data.blackmarket.weapon_skins or {}
        local data = use_cosmetics and weapon_skins or tweak_data.weapon
        local id = use_cosmetics and cosmetics.id or akimbo_gui_data and akimbo_gui_data.weapon_id or weapon_id
        local path = use_cosmetics and "weapon_skins/" or "textures/pd2/blackmarket/icons/weapons/"
        local item_tweak = data and id and data[id]
        local texture_path, rarity_path

        if item_tweak then
            local catalog = "guis/"
            local bundle_folder = item_tweak.texture_bundle_folder
            if bundle_folder then
                catalog = catalog .. "dlcs/"
                if use_cosmetics and item_tweak.texture_bundle_folder_is_short then
                    catalog = catalog .. "cash/safes/"
                end
                catalog = catalog .. tostring(bundle_folder) .. "/"
            end

            local texture_name
            if use_cosmetics then
                local skin_data = tweak_data.blackmarket.weapon_skins[cosmetics.id]
                if skin_data then
                    texture_name = skin_data.weapon_id == weapon_id and cosmetics.id or cosmetics.id .. "_" .. weapon_id
                end
            else
                texture_name = item_tweak.texture_name or tostring(id)
            end

            if texture_name then
                texture_path = catalog .. path .. texture_name
            end

            if use_cosmetics then
                if item_tweak.color then
                    rarity_path = "guis/dlcs/wcs/textures/pd2/blackmarket/icons/rarity_color"
                    texture_path = self:get_weapon_icon_path(weapon_id, nil)
                else
                    local rarity = item_tweak.rarity or "common"
                    local rarities = tweak_data.economy and tweak_data.economy.rarities or {}
                    rarity_path = rarities[rarity] and rarities[rarity].bg_texture
                end
            end
        end

        return texture_path, rarity_path
    end
end

if type(BlackMarketManager) == "table" and not _hu37_has_method(BlackMarketManager, "is_weapon_category_allowed_for_crew") then
    -- Keep the same categories supported by the contemporary vanilla game.
    local allowed_crew_weapon_categories = {
        assault_rifle = true,
        lmg = true,
        shotgun = true,
        smg = true,
        snp = true
    }

    function BlackMarketManager:is_weapon_category_allowed_for_crew(category)
        return not not allowed_crew_weapon_categories[category]
    end
end

if type(BlackMarketManager) == "table" and not _hu37_has_method(BlackMarketManager, "is_crew_item_unlocked") then
    function BlackMarketManager:is_crew_item_unlocked(item_id)
        local upgrades = tweak_data.upgrades or {}
        local skills = upgrades.crew_skill_definitions or {}
        local abilities = upgrades.crew_ability_definitions or {}
        return skills[item_id] ~= nil or abilities[item_id] ~= nil
    end
end

if type(BlackMarketManager) == "table" and not _hu37_has_method(BlackMarketManager, "crafted_mask_unlocked") then
    function BlackMarketManager:crafted_mask_unlocked(slot)
        local crafted = self:get_crafted_category_slot("masks", slot)
        if crafted and crafted.mask_id == "character_locked" then return true end
        if not crafted or not self:is_mask_slot_unlocked(slot) then
            return false
        end

        local mask_data = tweak_data.blackmarket.masks[crafted.mask_id]
        local global_value = crafted.global_value
        local global_value_data = global_value and tweak_data.lootdrop.global_values[global_value]
        if global_value_data and global_value_data.dlc and not (tweak_data.dlc and tweak_data.dlc[global_value] and tweak_data.dlc[global_value].free) then
            if managers.dlc and managers.dlc.has_dlc and not managers.dlc:has_dlc(global_value) then
                return false
            end
        end
        if mask_data and mask_data.dlc and managers.dlc and managers.dlc.is_dlc_unlocked and not managers.dlc:is_dlc_unlocked(mask_data.dlc) then
            return false
        end

        local default_blueprint = mask_data and mask_data.default_blueprint or {}
        local name_converter = {color = "colors", material = "materials", pattern = "textures"}
        for part_type, part in pairs(crafted.blueprint or {}) do
            local part_id = type(part) == "table" and part.id or part
            local part_global_value = type(part) == "table" and part.global_value
            if part_id and default_blueprint[part_type] ~= part_id and default_blueprint[name_converter[part_type]] ~= part_id then
                local part_global_data = part_global_value and tweak_data.lootdrop.global_values[part_global_value]
                if part_global_data and part_global_data.dlc and not (tweak_data.dlc and tweak_data.dlc[part_global_value] and tweak_data.dlc[part_global_value].free) then
                    if managers.dlc and managers.dlc.has_dlc and not managers.dlc:has_dlc(part_global_value) then
                        return false
                    end
                end
            end
        end

        return true
    end
end

if type(BlackMarketManager) == "table" and not _hu37_has_method(BlackMarketManager, "verfify_crew_loadout") then
    function BlackMarketManager:verfify_crew_loadout()
        if type(self.hu37_verify_equipment_progression) == "function" and not self:hu37_verify_equipment_progression() then return false end
        for index = 1, 3 do
            local loadout = self:henchman_loadout(index)
            if loadout.primary_slot and not self:get_crafted_category_slot("primaries", loadout.primary_slot) then
                self:set_henchman_weapon(index, "primaries", nil)
            end
            if loadout.secondary_slot and not self:get_crafted_category_slot("secondaries", loadout.secondary_slot) then
                self:set_henchman_weapon(index, "secondaries", nil)
            end
            if loadout.mask_slot and not self:get_crafted_category_slot("masks", loadout.mask_slot) then
                self:set_henchman_mask(index, nil)
            end
            if loadout.armor_variant and (not (tweak_data.blackmarket.armors and tweak_data.blackmarket.armors[loadout.armor_variant])
                or type(self.henchman_armor_unlocked) == "function" and self:henchman_armor_unlocked(loadout.armor_variant) == false) then
                loadout.armor_variant = "level_1"
            end
            if loadout.skill and not (tweak_data.upgrades.crew_skill_definitions or {})[loadout.skill] then
                loadout.skill = nil
            end
            if loadout.ability and not (tweak_data.upgrades.crew_ability_definitions or {})[loadout.ability] then
                loadout.ability = nil
            end
        end
    end
end

-- MenuSceneManager in U37.1 has the actual three mannequin preview from the mod,
-- but not the newer method names called by CrewManagementGui.
if type(MenuSceneManager) == "table" and not _hu37_has_method(MenuSceneManager, "set_henchmen_loadout") then
    function MenuSceneManager:set_henchmen_loadout(index)
        if self.set_henchmen_profile_preview then
            return self:set_henchmen_profile_preview(index)
        end
    end
end

if type(MenuSceneManager) == "table" and not _hu37_has_method(MenuSceneManager, "get_henchmen_character") then
    function MenuSceneManager:get_henchmen_character(index)
        index = math.max(1, math.min(3, tonumber(index) or 1))
        local preview_names = self._hu37_henchmen_character_names
        if type(preview_names) == "table" and preview_names[index] then
            return preview_names[index]
        end
        local blackmarket = managers and managers.blackmarket
        if blackmarket and type(blackmarket.preferred_henchmen) == "function" then
            local ok, selected = pcall(blackmarket.preferred_henchmen, blackmarket, index)
            if ok and selected then return selected end
        end
        return ({"russian", "german", "spanish"})[index]
    end
end

if type(MenuSceneManager) == "table" and not _hu37_has_method(MenuSceneManager, "set_henchmen_visible") then
    function MenuSceneManager:set_henchmen_visible(visible)
        for index = 1, 3 do
            local unit = self._hu37_henchmen_characters and self._hu37_henchmen_characters[index]
            if alive(unit) then
                self._character_visibilities[unit:key()] = visible == true
                self:_chk_character_visibility(unit)
            end
        end
    end
end

if type(MenuSceneManager) == "table" and not _hu37_has_method(MenuSceneManager, "set_henchmen_player_override") then
    function MenuSceneManager:set_henchmen_player_override(index)
        self._hu37_player_override = index
    end
end

-- Some Update 37.1 menu load orders expose the MenuSceneManager class before
-- the live managers.menu_scene instance receives later class patches. Ensure
-- the methods on the actual instance immediately before opening the component.
-- Existing native or third-party implementations are never overwritten.
function HenchmenU37.ensure_crew_scene_api(scene)
    if type(scene) ~= "table" then
        return false
    end

    if type(scene.get_henchmen_character) ~= "function" then
        scene.get_henchmen_character = function(self, index)
            index = math.max(1, math.min(3, tonumber(index) or 1))
            local names = self._hu37_henchmen_character_names
            if type(names) == "table" and names[index] then
                return names[index]
            end
            local blackmarket = managers and managers.blackmarket
            if blackmarket and type(blackmarket.preferred_henchmen) == "function" then
                local ok, character = pcall(blackmarket.preferred_henchmen, blackmarket, index)
                if ok and character then return character end
            end
            return ({"russian", "german", "spanish"})[index]
        end
    end

    if type(scene.set_henchmen_loadout) ~= "function" then
        scene.set_henchmen_loadout = function(self, index)
            if type(self.set_henchmen_profile_preview) == "function" then
                return self:set_henchmen_profile_preview(index)
            end
            if type(self.update_henchmen_previews) == "function" then
                return self:update_henchmen_previews()
            end
            return false
        end
    end

    if type(scene.set_henchmen_visible) ~= "function" then
        scene.set_henchmen_visible = function(self, visible, index)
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

    if type(scene.set_henchmen_player_override) ~= "function" then
        scene.set_henchmen_player_override = function(self, index)
            self._henchmen_player_override = index
            self._hu37_player_override = index
        end
    end

    if type(scene.update_henchmen_previews) ~= "function" then
        scene.update_henchmen_previews = function(self)
            if type(self.set_henchmen_profile_preview) ~= "function" then return false end
            local success = true
            for profile_index = 1, 3 do
                if self:set_henchmen_profile_preview(profile_index) == false then
                    success = false
                end
            end
            return success
        end
    end

    return type(scene.get_henchmen_character) == "function"
        and type(scene.set_henchmen_loadout) == "function"
        and type(scene.set_henchmen_visible) == "function"
        and type(scene.set_henchmen_player_override) == "function"
        and type(scene.update_henchmen_previews) == "function"
end

-- The modern GUI treats each profile's outfit slot as a player style. U37.1
-- has armor geometry variants instead, so the same original slot opens a native
-- BlackMarket grid populated with the seven U37 armor sequences.
if CrewManagementGui then
    local function _hu37_refresh(self, index, gui, visual)
        if self._hu37_refresh_after_selection then
            return self:_hu37_refresh_after_selection(index, gui, visual)
        end
        return (gui or self):reload()
    end
    local function _hu37_open_inventory(self, data)
        if self._hu37_open_inventory then return self:_hu37_open_inventory(data) end
        data._hu37_crew_inventory = true
        HenchmenU37._crew_inventory_pending = true
        return managers.menu:open_node("blackmarket_node", {data})
    end
    local function index_of(list, value)
        for i, item in ipairs(list) do
            if item == value then return i end
        end
    end

    function CrewManagementGui:create_suit_button(panel, index)
        local loadout = managers.blackmarket:henchman_loadout(index)
        local armor_id = loadout.armor_variant or "level_1"
        local armor = tweak_data.blackmarket.armors and tweak_data.blackmarket.armors[armor_id]
        local name = armor and _hu37_localized(armor.name_id, armor_id) or _hu37_localized("hu37_unknown_armor", "Unknown armor")
        local texture = "guis/textures/pd2/blackmarket/icons/armors/" .. tostring(armor_id)
        local category_text = managers.localization:to_upper_text("hu37_armor_slot")
        return CrewManagementGuiLoadoutItem:new(self, panel, {layer = 1, texture = texture, hu37_armor_icon = armor_id, hu37_fallback_text = name}, name, category_text,
            callback(self, self, "open_suit_menu", index),
            callback(self, self, "previous_suit", index),
            callback(self, self, "next_suit", index))
    end

    function CrewManagementGui:open_suit_menu(index)
        local new_node_data = {category = "armor_variants"}
        self:create_pages(new_node_data, index, "custom", nil, 3, 3, 1, "hu37_armor_slot")
        new_node_data.can_move_over_tabs = false
        new_node_data.selected_tab = 1
        new_node_data.hide_detection_panel = true
        new_node_data.custom_callback = {
            custom_select = callback(self, self, "select_armor_variant", index),
            custom_unselect = callback(self, self, "select_armor_variant", index)
        }
        new_node_data.topic_id = "hu37_armor_slot"
        new_node_data.topic_params = {weapon_category = _hu37_localized("hu37_armor_slot", "Armor model")}
        _hu37_open_inventory(self, new_node_data)
    end

    function CrewManagementGui:populate_armor_variants(index, data, gui)
        local armors = tweak_data.blackmarket.armors or {}
        local current = managers.blackmarket:henchman_loadout(index).armor_variant or "level_1"
        local ids = {}
        for armor_id, armor in pairs(armors) do
            if type(armor) == "table" and armor.sequence then
                table.insert(ids, armor_id)
            end
        end
        table.sort(ids, function(a, b)
            local an = tonumber(string.match(a, "level_(%d+)")) or 999
            local bn = tonumber(string.match(b, "level_(%d+)")) or 999
            if an == bn then return a < b end
            return an < bn
        end)
        for i, armor_id in ipairs(ids) do
            local armor = armors[armor_id]
            local unlocked = HenchmenU37.crew_blackmarket_boolean("henchman_armor_unlocked", armor_id)
            local equipped = unlocked and armor_id == current
            local level = HenchmenU37.crew_armor_required_level and HenchmenU37.crew_armor_required_level(armor_id) or 0
            data[i] = {
                name = armor_id,
                name_localized = _hu37_localized(armor.name_id, armor_id),
                category = "armor_variants",
                slot = i,
                unlocked = unlocked,
                equipped = equipped,
                level = level,
                skill_based = armor_id == "level_7",
                skill_name = armor_id == "level_7" and "bm_menu_skill_locked_level_7" or nil,
                lock_texture = not unlocked and (armor_id == "level_7" and "guis/textures/pd2/lock_skill" or "guis/textures/pd2/lock_level") or nil,
                bitmap_texture = "guis/textures/pd2/blackmarket/icons/armors/" .. armor_id,
                hu37_armor_icon = armor_id,
                hu37_icon_fallback = _hu37_localized(armor.name_id, armor_id),
                buttons = unlocked and {equipped and "custom_unselect" or "custom_select"} or {}
            }
            if HenchmenU37.crew_grid_item_icon then HenchmenU37.crew_grid_item_icon(data[i], data[i].bitmap_texture) end
        end
    end

    function CrewManagementGui:select_armor_variant(index, data, gui)
        if not data or not data.name or data.name == "empty" or data.unlocked == false
            or not HenchmenU37.crew_blackmarket_boolean("henchman_armor_unlocked", data.name) then return false end
        local success, reason = managers.blackmarket:set_henchman_armor_variant(index, data.name)
        if not success then
            Application:error("[HenchmenU37] Could not set armor variant", index, data.name, reason)
            return
        end
        _hu37_refresh(self, index, gui, true)
    end

    function CrewManagementGui:previous_suit(index)
        local ids = {}
        for armor_id, armor in pairs(tweak_data.blackmarket.armors or {}) do
            if type(armor) == "table" and armor.sequence and HenchmenU37.crew_blackmarket_boolean("henchman_armor_unlocked", armor_id) then
                table.insert(ids, armor_id)
            end
        end
        table.sort(ids)
        local loadout = managers.blackmarket:henchman_loadout(index)
        local current = loadout.armor_variant or "level_1"
        local position = index_of(ids, current) or 1
        local next_id = ids[position - 1] or ids[#ids]
        if next_id and next_id ~= current and managers.blackmarket:set_henchman_armor_variant(index, next_id) then
            _hu37_refresh(self, index, self, true)
        end
    end

    function CrewManagementGui:next_suit(index)
        local ids = {}
        for armor_id, armor in pairs(tweak_data.blackmarket.armors or {}) do
            if type(armor) == "table" and armor.sequence and HenchmenU37.crew_blackmarket_boolean("henchman_armor_unlocked", armor_id) then
                table.insert(ids, armor_id)
            end
        end
        table.sort(ids)
        if #ids == 0 then return end
        local loadout = managers.blackmarket:henchman_loadout(index)
        local current = loadout.armor_variant or "level_1"
        local position = index_of(ids, current) or 0
        local next_id = ids[position % #ids + 1]
        if next_id and next_id ~= current and managers.blackmarket:set_henchman_armor_variant(index, next_id) then
            _hu37_refresh(self, index, self, true)
        end
    end

    -- Modern suit/glove pages do not exist in Update 37.1. Keep all callbacks
    -- inside the supported armor-sequence picker instead of calling the newer
    -- BlackMarketManager player-style APIs.
    function CrewManagementGui:open_suit_customize_menu(index)
        return self:open_suit_menu(index)
    end

    function CrewManagementGui:populate_suits(index, data, gui)
        return self:populate_armor_variants(index, data, gui)
    end

    function CrewManagementGui:populate_suit_variations(index, data, gui)
        return self:populate_armor_variants(index, data, gui)
    end

    function CrewManagementGui:populate_gloves(index, data, gui)
        -- Update 37.1 AI mannequins have no player-style glove customization.
        return false
    end

    function CrewManagementGui:select_player_style(index, data, gui)
        return self:select_armor_variant(index, data, gui)
    end

    function CrewManagementGui:select_suit_variation(index, data, gui)
        return self:select_armor_variant(index, data, gui)
    end

    function CrewManagementGui:select_glove(index, data, gui)
        return false
    end

    -- The modern GUI can open a weapon-buy node, but Update 37.1's BlackMarketGui
    -- has no open_weapon_buy_menu API. Henchmen use the player's already-crafted
    -- inventory only, so disable this unreachable purchase path explicitly.
    function CrewManagementGui:buy_new_weapon(data, gui)
        return false
    end

    -- Use U37's existing crafted-inventory population methods, then adapt the
    -- resulting rows to the modern CrewManagementGui callback contract.
    local function crew_weapon_allowed(weapon)
        local category = weapon and (weapon.category or (weapon.categories and weapon.categories[1]))
        return category and HenchmenU37.crew_blackmarket_boolean("is_weapon_category_allowed_for_crew", category)
    end

    local function _hu37_add_default_weapon_row(index, data, category, loadout, crew_gui)
        local character = crew_gui._hu37_get_henchmen_character and crew_gui:_hu37_get_henchmen_character(index) or ({"russian", "german", "spanish"})[index]
        local slot_type = category == "secondaries" and "secondary" or "primary"
        local id = HenchmenU37.get_default_weapon_id and HenchmenU37.get_default_weapon_id(character, slot_type)
        local weapon_tweak = id and tweak_data.weapon[id]
        local name = _hu37_localized("menu_crew_defualt", "Default")
        if weapon_tweak and weapon_tweak.name_id then
            name = name .. " (" .. _hu37_localized(weapon_tweak.name_id, id) .. ")"
        end
        local icon = id and managers.blackmarket.get_weapon_icon_path and managers.blackmarket:get_weapon_icon_path(id)
        local selected = not loadout[slot_type]
        local row = {slot = 0, name = id or "default", name_localized = name,
            raw_name_localized = name, category = category, unlocked = true, equipped = selected,
            bitmap_texture = icon, global_value = "normal", hu37_default_weapon = true,
            is_loadout = true, buttons = selected and {} or {"w_equip"}}
        table.insert(data, 1, row)
        local columns = data.override_slots and data.override_slots[1] or 3
        while #data % columns ~= 0 do
            table.insert(data, {name = "empty", name_localized = "", category = category, slot = #data,
                unlocked = true, equipped = false, empty_slot = true, buttons = {}})
        end
    end

    function CrewManagementGui:populate_primaries(index, data, gui)
        gui = gui or (managers.menu_component and managers.menu_component._blackmarket_gui)
        if not gui or not gui.populate_weapon_category then return end
        gui:populate_weapon_category("primaries", data)
        local loadout = managers.blackmarket:henchman_loadout(index)
        for _, item in ipairs(data) do
            item.buttons = {}
            item.equipped = item.slot and loadout.primary_slot == item.slot or false
            local weapon_tweak = item.name and tweak_data.weapon[item.name]
            local supported = crew_weapon_allowed(weapon_tweak)
            if item.slot and not item.empty_slot and item.name ~= "empty" and item.unlocked and supported
                and HenchmenU37.crew_blackmarket_boolean("henchman_weapon_unlocked", item.name) then
                table.insert(item.buttons, item.equipped and "w_unequip" or "w_equip")
            elseif item.slot and not item.empty_slot and item.name ~= "empty" and supported and item.unlocked
                and not HenchmenU37.crew_blackmarket_boolean("henchman_weapon_unlocked", item.name) then
                item.unlocked = false
                item.lock_texture = item.lock_texture or "guis/textures/pd2/lock_level"
            elseif item.slot and not item.empty_slot and item.name ~= "empty" and not supported then
                item.unlocked = false
                item.lock_texture = "guis/textures/pd2/lock_incompatible"
                item.lock_text = _hu37_localized("menu_data_crew_not_allowed", "Not compatible with AI crew")
            end
            item.comparision_data = nil
            item.mini_icons = nil
        end
        _hu37_add_default_weapon_row(index, data, "primaries", loadout, self)
    end

    function CrewManagementGui:populate_masks(index, data, gui)
        gui = gui or (managers.menu_component and managers.menu_component._blackmarket_gui)
        if not gui or not gui.populate_masks then return end
        gui:populate_masks(data)
        local loadout = managers.blackmarket:henchman_loadout(index)
        local character = self._hu37_get_henchmen_character and self:_hu37_get_henchmen_character(index) or ({"russian", "german", "spanish"})[index]
        local default_selected = not loadout.mask or loadout.mask == "character_locked"
        local found_default = false
        for _, item in ipairs(data) do
            item.buttons = {}
            if item.name == "character_locked" then
                found_default = true
                item.hu37_default_mask = true
                item.unlocked = true
                item.equipped = default_selected
                item.name_localized = _hu37_localized("menu_crew_defualt", "Default")
                item.raw_name_localized = item.name_localized
                item.bitmap_texture = _hu37_get_mask_icon_path("character_locked", character) or item.bitmap_texture
                item.lock_texture, item.lock_text, item.dlc_locked = nil, nil, nil
                if not default_selected then table.insert(item.buttons, "m_equip") end
            else
                item.equipped = item.slot and loadout.mask_slot == item.slot or false
                if item.slot and not item.empty_slot and item.name ~= "empty" and item.unlocked then
                    table.insert(item.buttons, item.equipped and "custom_unselect" or "m_equip")
                end
            end
        end
        if not found_default then
            local row = {slot = 0, name = "character_locked", category = "masks", unlocked = true,
                name_localized = _hu37_localized("menu_crew_defualt", "Default"), global_value = "normal",
                bitmap_texture = _hu37_get_mask_icon_path("character_locked", character), hu37_default_mask = true,
                equipped = default_selected, buttons = default_selected and {} or {"m_equip"}}
            table.insert(data, 1, row)
        end
    end

    function CrewManagementGui:populate_custom(category, index, definitions, list, data, gui)
        definitions = definitions or {}
        list = list or {}
        local loadout = managers.blackmarket:henchman_loadout(index)
        local map = self:_create_member_loadout_map(category)
        local count = 0
        for _, name in ipairs(list) do
            local def = definitions[name]
            if def then
                count = count + 1
                local texture, rect = tweak_data.hud_icons:get_icon_data(def.icon)
                local equipped = loadout[category] == name
                local unlocked = HenchmenU37.crew_blackmarket_boolean("is_crew_item_unlocked", name)
                data[count] = {
                    slot = count,
                    name = name,
                    name_id = def.name_id,
                    name_localized = _hu37_localized(def.name_id, (name:gsub("^crew_ai_", ""):gsub("^crew_", ""):gsub("_", " "))),
                    bitmap_texture = texture,
                    hu37_texture_rect = rect,
                    category = category,
                    unlocked = unlocked,
                    equipped = equipped,
                    equipped_by = map[name] ~= index and map[name] or nil,
                    buttons = unlocked and {equipped and "custom_unselect" or "custom_select"} or {}
                }
                if HenchmenU37.crew_grid_item_icon then HenchmenU37.crew_grid_item_icon(data[count], texture, rect) end
            end
        end
        local slots = data.override_slots
        for i = count + 1, slots and slots[1] * slots[2] or count do
            data[i] = {slot = i, name = "empty", name_localized = "", category = category, unlocked = true, equipped = false, buttons = {}}
        end
    end

    -- populate_skill and populate_ability live alongside their ordered local
    -- lists in crewmanagementgui.lua. Both delegate to populate_custom above.
    function CrewManagementGui:populate_characters(index, data, gui)
        gui = gui or (managers.menu_component and managers.menu_component._blackmarket_gui)
        if gui and gui.populate_characters then gui:populate_characters(data) end
        local preferred = managers.blackmarket:preferred_henchmen()
        for _, item in ipairs(data) do
            local assigned
            if item.name and item.name ~= "empty" then
                for position = 1, 3 do
                    if preferred[position] == item.name or (preferred[position] and CriminalsManager.convert_old_to_new_character_workname(preferred[position]) == item.name) then
                        assigned = position
                        break
                    end
                end
            end
            item.equipped_by = assigned
            item.equipped = assigned ~= nil
            item.buttons = {}
            if item.name and item.name ~= "empty" and item.unlocked then
                table.insert(item.buttons, assigned and "custom_unselect" or "custom_select")
                table.insert(item.buttons, "c_clear_slots")
            end
        end
    end

    local function _hu37_cycle_weapon(gui, index, direction)
        local loadout = managers.blackmarket:henchman_loadout(index)
        local current = loadout.primary_slot or (direction > 0 and 0 or (tweak_data.gui.MAX_WEAPON_SLOTS or 72) + 1)
        local max_slots = tweak_data.gui.MAX_WEAPON_SLOTS or 72
        local slot = current + direction
        while slot >= 1 and slot <= max_slots do
            local crafted = managers.blackmarket:get_crafted_category_slot("primaries", slot)
            local weapon = crafted and tweak_data.weapon[crafted.weapon_id]
            if crafted and crew_weapon_allowed(weapon) then
                local ok = managers.blackmarket:set_henchman_weapon(index, "primaries", slot)
                if ok then _hu37_refresh(gui, index, gui, true); return end
            end
            slot = slot + direction
        end
        managers.blackmarket:set_henchman_weapon(index, "primaries", nil)
        _hu37_refresh(gui, index, gui, true)
    end

    function CrewManagementGui:previous_weapon_category(index)
        return _hu37_cycle_weapon(self, index, -1)
    end

    function CrewManagementGui:next_weapon_category(index)
        return _hu37_cycle_weapon(self, index, 1)
    end

    function CrewManagementGui:_hu37_cycle_mask(index, direction)
        local loadout = managers.blackmarket:henchman_loadout(index)
        local current = loadout.mask_slot or 0
        local slots = {0}
        for slot, crafted in pairs(managers.blackmarket:get_crafted_category("masks") or {}) do
            if type(slot) == "number" and slot > 0 and crafted.mask_id ~= "character_locked"
                and HenchmenU37.crew_blackmarket_boolean("crafted_mask_unlocked", slot) then
                table.insert(slots, slot)
            end
        end
        table.sort(slots)
        local pos = index_of(slots, current) or 1
        local target = slots[((pos - 1 + direction) % #slots) + 1]
        if target == current then return end
        local ok = managers.blackmarket:set_henchman_mask(index, target)
        if ok then return _hu37_refresh(self, index, self, true) end
    end

    function CrewManagementGui:previous_mask(index)
        return self:_hu37_cycle_mask(index, -1)
    end

    function CrewManagementGui:next_mask(index)
        return self:_hu37_cycle_mask(index, 1)
    end

    function CrewManagementGui:select_weapon(index, data, gui)
        if not data or not data.slot or data.unlocked == false then return false end
        local category = data.category or "primaries"
        local slot
        if not data.equipped and not data.hu37_default_weapon then
            slot = data.slot
        end
        local ok, reason = managers.blackmarket:set_henchman_weapon(index, category, slot)
        if not ok then
            Application:error("[HenchmenU37] Could not set crew weapon", index, category, slot, reason)
            return
        end
        _hu37_refresh(self, index, gui, true)
    end

    function CrewManagementGui:select_mask(index, data, gui)
        if not data then return end
        local slot
        if not data.equipped and not data.hu37_default_mask then
            slot = data.slot
        end
        local ok, reason = managers.blackmarket:set_henchman_mask(index, slot)
        if not ok then
            Application:error("[HenchmenU37] Could not set crew mask", index, slot, reason)
            return
        end
        _hu37_refresh(self, index, gui, true)
    end

    function CrewManagementGui:select_skill(params, data, gui)
        local category, index = unpack(params)
        if not data or not data.name or data.name == "empty" then return end
        local setter = category == "ability" and "set_henchman_ability" or "set_henchman_skill"
        local selected_item
        if not data.equipped then
            selected_item = data.name
        end
        local ok, reason = managers.blackmarket[setter](managers.blackmarket, index, selected_item)
        if not ok then
            Application:error("[HenchmenU37] Could not assign crew " .. category, index, data.name, reason)
            return
        end
        _hu37_refresh(self, index, gui, false)
    end

    function CrewManagementGui:select_ability(index, data, gui)
        self:select_skill({"ability", index}, data, gui)
    end

    -- The original modern menu reads tweak_data.upgrades.crew_descs, which is
    -- not present in Update 37.1. Keep the original inventory window and only
    -- add a safe description fallback instead of creating that table globally.
    function CrewManagementGui:open_custom_menu(params, category, custom_w, custom_h)
        local new_node_data = {category = category}
        local selected_tab = self:create_pages(new_node_data, params, "custom", nil, custom_w or 4, custom_h or 4, 1)

        new_node_data.can_move_over_tabs = false
        new_node_data.selected_tab = selected_tab
        new_node_data.scroll_tab_anywhere = false
        new_node_data.hide_detection_panel = true
        new_node_data.custom_callback = {
            custom_select = callback(self, self, "select_" .. category, params),
            custom_unselect = callback(self, self, "select_" .. category, params)
        }
        new_node_data.topic_id = "bm_menu_" .. category
        new_node_data.topic_params = {weapon_category = _hu37_localized("bm_menu_" .. category, category)}
        _hu37_open_inventory(self, new_node_data)
    end

    function CrewManagementGui:select_characters(data, gui)
        if not data or not data.name or data.name == "empty" then return end
        local preferred = managers.blackmarket:preferred_henchmen()
        if data.equipped_by then
            managers.blackmarket:set_preferred_henchmen(data.equipped_by, nil)
        else
            local free_index
            for i = 1, 3 do if not preferred[i] then free_index = i; break end end
            managers.blackmarket:set_preferred_henchmen(free_index or 3, data.name)
        end
        _hu37_refresh(self, nil, gui, true)
    end

    function CrewManagementGui:clear_character_order(data, gui)
        for i = 1, 3 do managers.blackmarket:set_preferred_henchmen(i, nil) end
        _hu37_refresh(self, nil, gui, true)
    end

    -- The current port only exposes the primary slot in the original loadout
    -- columns. Keep the method compatible if a later GUI calls the secondary.
    function CrewManagementGui:open_weapon_category_menu(category, index)
        local loadout = managers.blackmarket:henchman_loadout(index)
        local node_data = {category = category}
        self:create_pages(node_data, index, "weapon", category == "primaries" and loadout.primary_slot or loadout.secondary_slot, 3, 3, 1)
        node_data.can_move_over_tabs = true
        node_data.selected_tab = 1
        node_data.scroll_tab_anywhere = true
        node_data.hide_detection_panel = true
        node_data.custom_callback = {
            w_equip = callback(self, self, "select_weapon", index),
            w_unequip = callback(self, self, "select_weapon", index)
        }
        node_data.topic_id = "bm_menu_" .. category
        node_data.topic_params = {weapon_category = managers.localization:text("bm_menu_weapons")}
        _hu37_open_inventory(self, node_data)
    end

    function CrewManagementGui:open_mask_category_menu(index)
        local loadout = managers.blackmarket:henchman_loadout(index)
        local node_data = {category = "masks"}
        self:create_pages(node_data, index, "mask", loadout.mask_slot, 3, 3, 1)
        node_data.can_move_over_tabs = true
        node_data.selected_tab = 1
        node_data.scroll_tab_anywhere = true
        node_data.hide_detection_panel = true
        node_data.character_id = self:_hu37_get_henchmen_character(index)
        node_data.custom_callback = {m_equip = callback(self, self, "select_mask", index), custom_unselect = callback(self, self, "select_mask", index)}
        node_data.topic_id = "bm_menu_masks"
        node_data.topic_params = {weapon_category = managers.localization:text("bm_menu_masks")}
        _hu37_open_inventory(self, node_data)
    end

    function CrewManagementGui:create_pages(new_node_data, params, identifier, selected_slot, rows, columns, max_pages, name_id)
        local category = new_node_data.category
        new_node_data.is_loadout = true
        local page = {
            allow_preview = false,
            name = category,
            category = category,
            start_i = 1,
            start_crafted_item = 1,
            name_localized = name_id and _hu37_localized(name_id, category) or _hu37_localized("bm_menu_" .. category, category),
            override_slots = {columns or 3, rows or 3},
            identifier = (BlackMarketGui and BlackMarketGui.identifiers and BlackMarketGui.identifiers[identifier]) or Idstring(identifier or "custom")
        }
        -- U37 binds a named method to the BlackMarketGui under construction.
        -- menu_component._blackmarket_gui is still nil until its constructor returns.
        page.on_create_func_name = "_hu37_populate_crew_page"
        page._hu37_populate = callback(self, self, "populate_" .. category, params)
        table.insert(new_node_data, page)
        return 1
    end
end

if BlackMarketGui and not BlackMarketGui._hu37_populate_crew_page then
    function BlackMarketGui:_hu37_populate_crew_page(data)
        -- The same tab table is reused on reload. Do not retain old rows or
        -- native player actions such as selling or moving crafted equipment.
        for i = #data, 1, -1 do data[i] = nil end
        data._hu37_populate(data, self)
        for _, item in ipairs(data) do
            for i = #item, 1, -1 do item[i] = nil end
            item.double_click_btn = nil
            if item.empty_slot then item.mid_text = nil end
        end
    end
end

-- Add the custom inventory identifier and map modern custom actions to the
-- old BlackMarketGui button set only when the Update 37 implementation lacks them.
if BlackMarketGui and BlackMarketGui.identifiers and not BlackMarketGui.identifiers.custom then
    BlackMarketGui.identifiers.custom = Idstring("custom")
end

if BlackMarketGui and _hu37_has_method(BlackMarketGui, "show_btns") and not BlackMarketGui._hu37_show_btns_patched then
    BlackMarketGui._hu37_show_btns_patched = true
    local _hu37_old_show_btns = BlackMarketGui.show_btns

    local function _hu37_add_button(gui, id, text_id)
        if not gui._btns or gui._btns[id] or not gui._buttons or not BlackMarketGuiButtonItem then return end
        local data = {
            prio = id == "c_clear_slots" and 2 or 1,
            btn = id == "c_clear_slots" and "BTN_Y" or "BTN_A",
            pc_btn = nil,
            name = text_id or "bm_menu_btn_equip_weapon",
            callback = function() end
        }
        gui._btns[id] = BlackMarketGuiButtonItem:new(gui._buttons, data, 10)
    end

    function BlackMarketGui:show_btns(slot)
        if self._data and self._data[1] and self._data[1]._hu37_populate and self._data.custom_callback and slot and slot._data and slot._data.buttons then
            _hu37_add_button(self, "w_unequip", "hu37_unassign")
            _hu37_add_button(self, "custom_select", "hu37_assign")
            _hu37_add_button(self, "custom_unselect", "hu37_unassign")
            _hu37_add_button(self, "c_clear_slots", "hu37_clear_slots")

            local source = slot._data
            local actions = source.buttons
            local old_count = #source
            local old_numeric = {}
            for i = 1, old_count do old_numeric[i] = source[i]; source[i] = nil end

            local custom_actions = {}
            for _, action in ipairs(actions) do
                local button_id = action
                if self._btns[button_id] then
                    table.insert(source, button_id)
                    custom_actions[button_id] = action
                end
            end

            local result = _hu37_old_show_btns(self, slot)

            for button_id, action in pairs(custom_actions) do
                local action_name = action
                local button = self._btns[button_id]
                if button and button._data then
                    if not button._hu37_original_callback then
                        button._hu37_original_callback = button._data.callback
                    end
                    local original = button._hu37_original_callback
                    button._data.callback = function(slot_data, topic_params)
                        local callbacks = self._data and self._data.custom_callback
                        local callback_func = callbacks and callbacks[action_name]
                        if callback_func then
                            return callback_func(slot_data, self)
                        end
                        if original then return original(slot_data, topic_params) end
                    end
                end
            end

            for i = 1, #source do source[i] = nil end
            for i, value in ipairs(old_numeric) do source[i] = value end
            return result
        end

        return _hu37_old_show_btns(self, slot)
    end
end

-- The native slot constructor normally assumes every icon is a texture.
-- For these two crew grids only, draw the original DDS alpha-mask art directly
-- in the native slot panel after its normal setup. No affecting player items.
if BlackMarketGuiSlotItem and _hu37_has_method(BlackMarketGuiSlotItem, "init") and not BlackMarketGuiSlotItem._hu37_crew_art_patched then
    BlackMarketGuiSlotItem._hu37_crew_art_patched = true
    local original_init = BlackMarketGuiSlotItem.init
    function BlackMarketGuiSlotItem:init(main_panel, data, x, y, w, h, ...)
        local art_id = data and data.hu37_crew_icon
        if art_id then
            -- No bitmap or streaming spinner: this icon is native geometry.
            data.bitmap_texture = nil
            data.hu37_texture_rect = nil
        end
        original_init(self, main_panel, data, x, y, w, h, ...)
        if not art_id or not alive(self._panel) then return end
        local draw = HenchmenU37.create_crew_art
        if draw then
            self._hu37_crew_art = draw(self._panel, art_id, math.min(self._panel:w(), self._panel:h()) * 0.8, 1)
        end
        if not self._hu37_crew_art then
            -- Always display readable names even if GUI setup is exceptional.
            local label = data.hu37_icon_fallback or data.name_localized or ""
            data.mid_text = {
                noselected_text = label, selected_text = label,
                noselected_color = tweak_data.screen_colors.button_stage_3,
                selected_color = tweak_data.screen_colors.button_stage_2
            }
            local t = self._panel:text({
                name = "text", text = label, align = "center", vertical = "center",
                font = tweak_data.menu.pd2_medium_font, font_size = tweak_data.menu.pd2_medium_font_size,
                color = data.mid_text.noselected_color, layer = 2, wrap = true, word_wrap = true
            })
            t:grow(-10, -10)
            t:move(5, 5)
            self._text_in_mid = true
        end
    end
end

-- The old stock armor art has a large transparent border, and the native
-- inventory highlight animation shrinks the whole texture to 65%. Crop
-- the unused border, preserve aspect and reserve the equipped-label band.
-- This only changes the crew armor grid, not the player's armor inventory.
local function _hu37_layout_crew_armor(slot, highlighted)
    local data, bitmap, panel = slot._data, slot._bitmap, slot._panel
    if not data or not data.hu37_armor_icon or not alive(bitmap) or not alive(panel) then return false end
    local tw, th = bitmap:texture_width(), bitmap:texture_height()
    if type(tw) ~= "number" or type(th) ~= "number" or tw <= 0 or th <= 0 then return false end
    local rect = slot._hu37_armor_rect
    if not rect and HenchmenU37.crew_armor_texture_rect then
        rect = HenchmenU37.crew_armor_texture_rect(data.hu37_armor_icon, tw, th)
        slot._hu37_armor_rect = rect
    end
    if rect and bitmap.set_texture_rect then
        bitmap:set_texture_rect(rect[1], rect[2], rect[3], rect[4])
        tw, th = rect[3], rect[4]
    end
    local w, h = panel:w(), panel:h()
    if w <= 0 or h <= 0 then return false end
    local top = math.min(h * 0.3, (tweak_data.menu.pd2_small_font_size or 16) + 8)
    local inset = math.min(5, h * 0.05)
    local content_h = math.max(1, h - top - inset)
    local content_w = math.max(1, w - 2 * inset)
    local fit = math.min(content_w / tw, content_h / th) * (highlighted and 0.96 or 0.84)
    if bitmap.stop then bitmap:stop() end
    bitmap:set_size(tw * fit, th * fit)
    bitmap:set_center(w / 2, top + content_h / 2)
    return true
end

if BlackMarketGuiSlotItem and _hu37_has_method(BlackMarketGuiSlotItem, "set_highlight") and not BlackMarketGuiSlotItem._hu37_armor_highlight_patched then
    BlackMarketGuiSlotItem._hu37_armor_highlight_patched = true
    local old_highlight = BlackMarketGuiSlotItem.set_highlight
    function BlackMarketGuiSlotItem:set_highlight(highlight, instant)
        if not self._loading_texture and _hu37_layout_crew_armor(self, highlight) then return end
        return old_highlight(self, highlight, instant)
    end
end

if BlackMarketGuiSlotItem and _hu37_has_method(BlackMarketGuiSlotItem, "texture_loaded_clbk") and not BlackMarketGuiSlotItem._hu37_texture_rect_patched then
    BlackMarketGuiSlotItem._hu37_texture_rect_patched = true
    local _hu37_old_texture_loaded_clbk = BlackMarketGuiSlotItem.texture_loaded_clbk
    function BlackMarketGuiSlotItem:texture_loaded_clbk(texture_idstring, ...)
        self._hu37_armor_rect = nil
        _hu37_old_texture_loaded_clbk(self, texture_idstring, ...)
        local data = self._data
        if not data or not self._bitmap or not alive(self._bitmap) then return end
        local rect = data.hu37_texture_rect
        if data.hu37_icon_fallback and (self._bitmap:texture_width() <= 0 or self._bitmap:texture_height() <= 0) then
            -- Native U37 creates a zero-sized bitmap when an entry exists in
            -- DB but the texture cannot be loaded. Leave a readable item
            -- rather than an endless loading spinner or an invisible icon.
            self._panel:remove(self._bitmap)
            self._bitmap = nil
            data.mid_text = {
                noselected_text = data.hu37_icon_fallback, selected_text = data.hu37_icon_fallback,
                noselected_color = tweak_data.screen_colors.button_stage_3,
                selected_color = tweak_data.screen_colors.button_stage_2
            }
            local text = self._panel:child("text")
            if not alive(text) then
                text = self._panel:text({
                    name = "text", text = data.hu37_icon_fallback,
                    align = "center", vertical = "center",
                    font = tweak_data.menu.pd2_medium_font,
                    font_size = tweak_data.menu.pd2_medium_font_size,
                    color = data.mid_text.noselected_color,
                    blend_mode = "add", layer = 2, wrap = true, word_wrap = true
                })
                text:grow(-10, -10)
                text:move(5, 5)
            end
            self._text_in_mid = true
            return
        end
        if _hu37_layout_crew_armor(self, self._highlighted) then return end
        if rect then
            -- U37's native bitmap supports set_texture_rect(x,y,w,h);
            -- set_image(texture) in the original callback does not crop.
            self._bitmap:set_texture_rect(unpack(rect))
        end
    end
end

-- U37 sizes text fields immediately after set_info_text. Filling them in a
-- post-hook on update_info_text leaves a zero-height panel for custom tabs.
if BlackMarketGui and _hu37_has_method(BlackMarketGui, "set_info_text") and not BlackMarketGui._hu37_info_text_patched then
    BlackMarketGui._hu37_info_text_patched = true
    local set_info_text = BlackMarketGui.set_info_text
    function BlackMarketGui:set_info_text(id, text, color)
        local tab = self._tabs and self._tabs[self._selected]
        local page = tab and tab._data
        local item = self._slot_data
        if page and page._hu37_populate and item and id == 3 and item.lock_text then
            text = item.lock_text
        elseif page and page._hu37_populate and page.identifier == BlackMarketGui.identifiers.custom and item then
            if id == 1 then
                text = item.name_localized or ""
            elseif id == 4 and item.name_id then
                text = _hu37_localized(item.name_id .. "_desc", "")
                if item.equipped_by then
                    text = managers.localization:text("menu_crew_slot_index", {index = item.equipped_by}) .. "\n" .. text
                end
            end
        end
        return set_info_text(self, id, text, color)
    end
end
