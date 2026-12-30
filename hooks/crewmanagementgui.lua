-- Ported from the original modern PAYDAY 2 CrewManagementGui.
-- The class is loaded only on versions which do not provide the native one.
if not WalletGuiObject then
    pcall(require, "lib/managers/menu/walletguiobject")
end

if CrewManagementGui then
    return
end

CrewManagementGui = class()
CrewManagementGui._hu37_ported = true

local massive_font = tweak_data.menu.pd2_massive_font
local large_font = tweak_data.menu.pd2_large_font
local medium_font = tweak_data.menu.pd2_medium_font
local small_font = tweak_data.menu.pd2_small_font
local tiny_font = tweak_data.menu.tiny_font
local massive_font_size = tweak_data.menu.pd2_massive_font_size
local large_font_size = tweak_data.menu.pd2_large_font_size
local medium_font_size = tweak_data.menu.pd2_medium_font_size
local small_font_size = tweak_data.menu.pd2_small_font_size
local tiny_font_size = tweak_data.menu.pd2_tiny_font_size
local crew_skills = {
	"crew_healthy",
	"crew_sturdy",
	"crew_evasive",
	"crew_motivated",
	"crew_regen",
	"crew_quiet",
	"crew_generous",
	"crew_eager"
}
local crew_abilities = {
	"crew_interact",
	"crew_inspire",
	"crew_scavenge",
	"crew_ai_ap_ammo",
	"crew_ai_cable_ties",
	"crew_ai_flashbang",
	"crew_ai_counter_strike",
	"crew_ai_counter_tase"
}

-- Compatibility helpers are installed when the Crew Management component is
-- opened, not when MenuComponentManager is first required. Keep GUI callbacks
-- safe during unusual load orders and while other mods replace manager tables.
local function _hu37_crew_blackmarket_boolean(method_name, ...)
    local compatibility = HenchmenU37 and HenchmenU37.crew_blackmarket_boolean
    if type(compatibility) == "function" then
        local ok, value = pcall(compatibility, method_name, ...)
        if ok then return value == true end
    end

    local blackmarket = managers and managers.blackmarket
    local method = blackmarket and blackmarket[method_name]
    if type(method) == "function" then
        local ok, value = pcall(method, blackmarket, ...)
        if ok then return value == true end
    end

    return false
end

-- U37.1 does not expose every modern BlackMarketManager icon helper.
-- Resolve methods defensively and keep a direct tweak-data fallback so this
-- screen never crashes because a compatibility method was not inherited by
-- the live manager instance.
local function _hu37_safe_manager_method(manager, method_name, ...)
    if not manager then return false end
    local lookup_ok, method = pcall(function() return manager[method_name] end)
    if not lookup_ok or type(method) ~= "function" then return false end
    local ok, first, second, third = pcall(method, manager, ...)
    if not ok then return false end
    return true, first, second, third
end

local function _hu37_mask_icon_path(mask_id, character)
    local blackmarket_tweak = tweak_data and tweak_data.blackmarket
    local masks = blackmarket_tweak and blackmarket_tweak.masks or {}
    local icon_id = type(mask_id) == "string" and mask_id or "character_locked"

    -- In U37.1, character_locked.<name> contains a unit resource path, not a
    -- mask ID. Keep the generic character_locked icon rather than building a
    -- bogus icon path from that unit resource.
    if icon_id == "character_locked" then
        local converted = character
        if character and CriminalsManager and type(CriminalsManager.convert_old_to_new_character_workname) == "function" then
            local ok, value = pcall(CriminalsManager.convert_old_to_new_character_workname, character)
            if ok then converted = value end
        end
        local mapped = masks.character_locked and converted and masks.character_locked[converted]
        if type(mapped) == "string" and masks[mapped] then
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

local function _hu37_get_mask_icon(manager, mask_id, character)
    local ok, texture = _hu37_safe_manager_method(manager, "get_mask_icon", mask_id, character)
    if ok and type(texture) == "string" and texture ~= "" then
        return texture
    end
    if HenchmenU37 and type(HenchmenU37.get_mask_icon_path) == "function" then
        local path_ok, path = pcall(HenchmenU37.get_mask_icon_path, mask_id, character)
        if path_ok and type(path) == "string" and path ~= "" then return path end
    end
    return _hu37_mask_icon_path(mask_id, character)
end

local function _hu37_get_character_icon(manager, character)
    local ok, texture = _hu37_safe_manager_method(manager, "get_character_icon", character)
    if ok and type(texture) == "string" and texture ~= "" then return texture end
    local workname = character
    if character and CriminalsManager and type(CriminalsManager.convert_old_to_new_character_workname) == "function" then
        local converted, value = pcall(CriminalsManager.convert_old_to_new_character_workname, character)
        if converted and value then workname = value end
    end
    local chars = tweak_data and tweak_data.blackmarket and tweak_data.blackmarket.characters or {}
    local data = (character and chars[character]) or (workname and chars[workname]) or {}
    local catalog = "guis/"
    if data.texture_bundle_folder then catalog = catalog .. "dlcs/" .. tostring(data.texture_bundle_folder) .. "/" end
    return catalog .. "textures/pd2/blackmarket/icons/characters/" .. tostring(workname or "russian")
end

local function _hu37_get_weapon_icon(manager, weapon_id, cosmetics)
    local ok, texture, rarity = _hu37_safe_manager_method(manager, "get_weapon_icon_path", weapon_id, cosmetics)
    if ok and type(texture) == "string" and texture ~= "" then return texture, rarity end
    local weapon = weapon_id and tweak_data and tweak_data.weapon and tweak_data.weapon[weapon_id]
    local bundle = weapon and weapon.texture_bundle_folder
    local catalog = "guis/"
    if bundle then catalog = catalog .. "dlcs/" .. tostring(bundle) .. "/" end
    return catalog .. "textures/pd2/blackmarket/icons/weapons/" .. tostring(weapon and weapon.texture_name or weapon_id or "unknown"), nil
end

local function _hu37_gui_localized(string_id, fallback)
    if type(string_id) == "string" and string_id ~= "" and managers and managers.localization then
        local localization = managers.localization
        if type(localization.exists) == "function" then
            local ok, exists = pcall(localization.exists, localization, string_id)
            if ok and exists then
                local text_ok, value = pcall(localization.text, localization, string_id)
                if text_ok and type(value) == "string" and value ~= "" and string.sub(value, 1, 7) ~= "ERROR: " then
                    return value
                end
            end
        elseif type(localization.text) == "function" then
            local ok, value = pcall(localization.text, localization, string_id)
            if ok and type(value) == "string" and value ~= "" and string.sub(value, 1, 7) ~= "ERROR: " then
                return value
            end
        end
    end
    return fallback or tostring(string_id or "")
end

local function _hu37_get_armor_ids(unlocked_only)
    local armors = tweak_data and tweak_data.blackmarket and tweak_data.blackmarket.armors or {}
    local ids = {}
    for armor_id, armor_data in pairs(armors) do
        if type(armor_data) == "table" and type(armor_data.sequence) == "string" and armor_data.sequence ~= ""
            and (not unlocked_only or _hu37_crew_blackmarket_boolean("henchman_armor_unlocked", armor_id)) then
            table.insert(ids, armor_id)
        end
    end
    table.sort(ids, function(a, b)
        local an = tonumber(string.match(a, "level_(%d+)")) or 999
        local bn = tonumber(string.match(b, "level_(%d+)")) or 999
        if an == bn then return tostring(a) < tostring(b) end
        return an < bn
    end)
    return ids
end

local function make_fine_text(text)
	local x, y, w, h = text:text_rect()

	text:set_size(w, h)
	text:set_position(math.round(text:x()), math.round(text:y()))
end

-- Native armor icons have a large transparent border. The supplied 256x256
-- armor DDS alpha bounds, padded by eight texels on every side, retain the
-- stock artwork while reserving more of the slot for the visible armor.
HenchmenU37 = HenchmenU37 or {}
local armor_crop = {
    level_1 = {35, 20, 187, 214},
    level_2 = {71, 46, 114, 146},
    level_3 = {58, 31, 136, 189},
    level_4 = {63, 24, 129, 197},
    level_5 = {28, 26, 199, 194},
    level_6 = {53, 20, 149, 217},
    level_7 = {65, 12, 124, 234}
}
function HenchmenU37.crew_armor_texture_rect(id, width, height)
    local rect = armor_crop[id]
    -- Only crop the square stock texture layout. Unknown custom textures
    -- and rectangular variants retain the full native dimensions.
    if not rect or type(width) ~= "number" or type(height) ~= "number" or width <= 0 or width ~= height then return nil end
    local scale = width / 256
    local x, y = math.floor(rect[1] * scale), math.floor(rect[2] * scale)
    return {x, y, math.min(width - x, math.ceil((rect[1] + rect[3]) * scale) - x),
        math.min(height - y, math.ceil((rect[2] + rect[4]) * scale) - y)}
end

local function fit_texture(bitmap, target_w, target_h, armor_id)
	local texture_width = bitmap:texture_width()
	local texture_height = bitmap:texture_height()
	local panel_width, panel_height = bitmap:parent():size()
	if not texture_width or not texture_height or texture_width <= 0 or texture_height <= 0 then return false end
    if armor_id and HenchmenU37.crew_armor_texture_rect and bitmap.set_texture_rect then
        local rect = HenchmenU37.crew_armor_texture_rect(armor_id, texture_width, texture_height)
        if rect then
            bitmap:set_texture_rect(rect[1], rect[2], rect[3], rect[4])
            texture_width, texture_height = rect[3], rect[4]
        end
    end

	target_w = target_w or bitmap:parent():w()
	target_h = target_h or bitmap:parent():h()

	if not target_w or not target_h or target_w <= 0 or target_h <= 0 then return false end
	local aspect = target_w / target_h
	local sw = math.max(texture_width, texture_height * aspect)
	local sh = math.max(texture_height, texture_width / aspect)
	local dw = texture_width / sw
	local dh = texture_height / sh

	bitmap:set_size(math.round(dw * target_w), math.round(dh * target_h))
	return true
end

local function select_anim(object, size, instant)
	local current_width = object:w()
	local current_height = object:h()
	local end_width = size[1]
	local end_height = size[2]
	local cx, cy = object:center()

	if instant then
		object:set_size(end_width, end_height)
		object:set_center(cx, cy)
	else
		over(0.2, function(p)
			object:set_size(math.lerp(current_width, end_width, p), math.lerp(current_height, end_height, p))
			object:set_center(cx, cy)
		end)
	end
end

local function unselect_anim(object, size, instant)
	local current_width = object:w()
	local current_height = object:h()
	local end_width = size[1] * 0.8
	local end_height = size[2] * 0.8
	local cx, cy = object:center()

	if instant then
		object:set_size(end_width, end_height)
		object:set_center(cx, cy)
	else
		over(0.2, function(p)
			object:set_size(math.lerp(current_width, end_width, p), math.lerp(current_height, end_height, p))
			object:set_center(cx, cy)
		end)
	end
end

local function select_anim_text(object, font_size, instant)
	local current_size = object:font_size()
	local end_font_size = font_size
	local cx, cy = object:center()

	if instant then
		object:set_font_size(end_font_size)
		make_fine_text(object)
		object:set_center(cx, cy)
	else
		over(0.2, function(p)
			object:set_font_size(math.lerp(current_size, end_font_size, p))
			make_fine_text(object)
			object:set_center(cx, cy)
		end)
	end
end

local function unselect_anim_text(object, font_size, instant)
	local current_size = object:font_size()
	local end_font_size = font_size * 0.8
	local cx, cy = object:center()

	if instant then
		object:set_font_size(end_font_size)
		make_fine_text(object)
		object:set_center(cx, cy)
	else
		over(0.2, function(p)
			object:set_font_size(math.lerp(current_size, end_font_size, p))
			make_fine_text(object)
			object:set_center(cx, cy)
		end)
	end
end

if not MenuCallbackHandler.update_crew_loadout then
    function MenuCallbackHandler:update_crew_loadout(index)
        if managers.menu_scene and managers.menu_scene.set_henchmen_loadout then
            managers.menu_scene:set_henchmen_loadout(index)
        end
    end
end

if not MenuCallbackHandler.reset_crew_outfit then
    function MenuCallbackHandler:reset_crew_outfit()
        local scene = managers.menu_scene
        if scene and scene.set_henchmen_visible then scene:set_henchmen_visible(true) end
    end
end

if not MenuCallbackHandler.reset_henchmen_player_override then
    function MenuCallbackHandler:reset_henchmen_player_override()
        if managers.menu_scene and managers.menu_scene.set_henchmen_player_override then
            managers.menu_scene:set_henchmen_player_override(nil)
        end
    end
end

-- Refresh only the 2D crew cards; the component retains the same scene.
function CrewManagementGui:reload()
    self._hu37_refresh = true
end

function CrewManagementGui:_hu37_open_inventory(data)
    data._hu37_crew_inventory = true
    local component = managers.menu_component
    if component then component._hu37_crew_inventory_pending = true end
    managers.menu:open_node("blackmarket_node", {data})
end

-- Visual selections alone update the affected preview. Skills and abilities
-- have no effect on its appearance. Nil index is reserved for priority changes.
function CrewManagementGui:_hu37_refresh_after_selection(index, gui, visual)
    if visual then
        local scene = managers.menu_scene
        if scene and scene.set_henchmen_profile_preview then
            if index then
                scene:set_henchmen_profile_preview(index)
            else
                for i = 1, 3 do scene:set_henchmen_profile_preview(i) end
            end
        end
    end
    (gui or self):reload()
end

-- Resolve the character shown for one Henchmen preview without requiring the
-- modern MenuSceneManager:get_henchmen_character API (absent in Update 37.1).
function CrewManagementGui:_hu37_get_mask_icon(mask_id, character)
    return _hu37_get_mask_icon(managers and managers.blackmarket, mask_id, character)
end

function CrewManagementGui:_hu37_get_henchmen_character(index)
    index = math.max(1, math.min(3, tonumber(index) or 1))

    local scene = managers and managers.menu_scene
    if scene then
        if type(scene.get_henchmen_character) == "function" then
            local ok, character = pcall(scene.get_henchmen_character, scene, index)
            if ok and character then
                return character
            end
        end

        local preview_names = scene._hu37_henchmen_character_names
        if type(preview_names) == "table" and preview_names[index] then
            return preview_names[index]
        end
    end

    local blackmarket = managers and managers.blackmarket
    if blackmarket and type(blackmarket.preferred_henchmen) == "function" then
        local ok, character = pcall(blackmarket.preferred_henchmen, blackmarket, index)
        if ok and character then
            return character
        end
    end

    return ({"russian", "german", "spanish"})[index]
end

local function _hu37_verify_crew_loadout()
	local blackmarket = managers and managers.blackmarket
	if blackmarket and type(blackmarket.verfify_crew_loadout) == "function" then
		local ok, err = pcall(blackmarket.verfify_crew_loadout, blackmarket)
		if not ok then
			Application:error("[HenchmenU37] Crew loadout verification failed", err)
		end
	end
end

function CrewManagementGui:init(ws, fullscreen_ws, node)
    if HenchmenU37 and type(HenchmenU37.ensure_crew_blackmarket_api) == "function" then
        local api_ok = HenchmenU37.ensure_crew_blackmarket_api(managers and managers.blackmarket)
        if not api_ok then
            Application:error("[HenchmenU37] BlackMarketManager icon API is unavailable")
        end
    end

	if managers.menu_component and type(managers.menu_component.close_contract_gui) == "function" then
		managers.menu_component:close_contract_gui()
	end
	_hu37_verify_crew_loadout()
	if HenchmenU37 and HenchmenU37.ensure_localization then HenchmenU37.ensure_localization() end

	if alive(CrewManagementGui.panel_crash_protection) then
		CrewManagementGui.panel_crash_protection:parent():remove(CrewManagementGui.panel_crash_protection)
	end

	self._node = node
	node:parameters().data = node:parameters().data or {}
	self._panel = ws:panel():panel()
	CrewManagementGui.panel_crash_protection = self._panel
	self._item_w = 128
	self._item_h = 100
	self._image_max_h = 64
	self._item_h = 84
	self._buttons = {}
	self._buttons_no_nav = {}

	local title_text = self._panel:text({
		text = managers.localization:to_upper_text("menu_crew_management"),
		font = large_font,
		font_size = large_font_size
	})

	make_fine_text(title_text)

	local loadout_text = self._panel:text({
		text = managers.localization:text("menu_crew_loadout_order"),
		font = medium_font,
		font_size = medium_font_size,
		y = medium_font_size
	})

	make_fine_text(loadout_text)

	local info_panel

	if managers.menu:is_pc_controller() then
		info_panel = self._panel:panel({
			h = 24,
			w = 30
		})

		local info_icon = info_panel:bitmap({
			texture = "guis/textures/pd2/blackmarket/inv_newdrop"
		})

		info_icon:set_texture_coordinates(Vector3(0, 16, 0), Vector3(16, 16, 0), Vector3(0, 0, 0), Vector3(16, 0, 0))
		info_icon:set_center(info_panel:center())

		local info_button = CrewManagementGuiButton:new(self, callback(self, self, "show_help_dialog"), true)

		info_button._panel = info_panel
		info_button._select_col = Color.white:with_alpha(0.25)
		info_button._normal_col = Color.white

		function info_button:_selected_changed(state)
			info_icon:set_color(state and self._select_col or self._normal_col)
		end
	end

	self._1_panel = self._panel:panel({
		h = 0,
		w = self._item_w,
		y = loadout_text:bottom()
	})
	self._2_panel = self._panel:panel({
		h = 0,
		w = self._item_w,
		y = loadout_text:bottom()
	})
	self._3_panel = self._panel:panel({
		h = 0,
		w = self._item_w,
		y = loadout_text:bottom()
	})
	self._btn_panels = {
		self._1_panel,
		self._2_panel,
		self._3_panel
	}

	self._3_panel:set_right(self._panel:right() - 10)
	self._2_panel:set_right(self._3_panel:left() - 10)
	self._1_panel:set_right(self._2_panel:left() - 10)

	for i, panel in pairs(self._btn_panels) do
		local slot_text = self._panel:text({
			text = managers.localization:text("menu_crew_slot_index", {
				index = i
			}),
			font = small_font,
			font_size = small_font_size
		})

		make_fine_text(slot_text)
		slot_text:set_lefttop(panel:lefttop())
		panel:set_top(slot_text:bottom())
	end

	loadout_text:set_left(self._1_panel:left())

	if info_panel then
		info_panel:set_center_y(loadout_text:center_y())
		info_panel:set_left(loadout_text:right())
	end

	self:create_mask_button(self._1_panel, 1)
	self:create_mask_button(self._2_panel, 2)
	self:create_mask_button(self._3_panel, 3)
	self:new_row()
	self:create_weapon_button(self._1_panel, 1)
	self:create_weapon_button(self._2_panel, 2)
	self:create_weapon_button(self._3_panel, 3)
	self:new_row()
	self:create_ability_button(self._1_panel, 1)
	self:create_ability_button(self._2_panel, 2)
	self:create_ability_button(self._3_panel, 3)
	self:new_row()
	self:create_skill_button(self._1_panel, 1)
	self:create_skill_button(self._2_panel, 2)
	self:create_skill_button(self._3_panel, 3)
	self:new_row()
	self:create_suit_button(self._1_panel, 1)
	self:create_suit_button(self._2_panel, 2)
	self:create_suit_button(self._3_panel, 3)
	self:new_row()

	local char_text = self._panel:text({
		text = managers.localization:text("menu_crew_character_order"),
		font = medium_font,
		font_size = medium_font_size
	})

	make_fine_text(char_text)

	local cc_padding = 20

	cc_padding = 10

	char_text:set_top(self._1_panel:bottom() + cc_padding)
	char_text:set_left(self._1_panel:left())

	local cc_panel = self._panel:panel({
		w = self._3_panel:right() - self._1_panel:left()
	})

	cc_panel:set_left(self._1_panel:left())
	cc_panel:set_top(char_text:bottom())

	local char_height = 70

	char_height = 64

	local char_panel = cc_panel:panel({
		w = 0,
		h = char_height
	})
	local char_images = self:_populate_character_priority_row(char_panel, char_height)

	char_panel:set_center_x(cc_panel:w() / 2)
	char_panel:set_top(15)
	cc_panel:set_h(char_panel:h() + 30)

	local char_btn = CrewManagementGuiButton:new(self, callback(self, self, "open_character_menu", 1))

	char_btn._panel = cc_panel
	char_btn._select_panel = BoxGuiObject:new(cc_panel, {
		sides = {
			2,
			2,
			2,
			2
		}
	})

	function char_btn:_selected_changed(state, instant)
		CrewManagementGuiButton._selected_changed(self, state, instant)

		for _, entry in pairs(char_images) do
			entry.object:animate(state and select_anim or unselect_anim, entry.size, instant)
		end
	end

	char_btn:_selected_changed(false, true)

	do
		local v = cc_panel

		BoxGuiObject:new(v, {
			sides = {
				1,
				1,
				1,
				1
			}
		})
		v:bitmap({
			alpha = 1,
			halign = "scale",
			layer = -1,
			render_template = "VertexColorTexturedBlur3D",
			texture = "guis/textures/test_blur_df",
			valign = "scale",
			w = v:w(),
			h = v:h()
		})
		v:rect({
			alpha = 0.4,
			layer = -1,
			color = Color.black
		})
	end

	for _, v in pairs(self._btn_panels) do
		BoxGuiObject:new(v, {
			sides = {
				1,
				1,
				2,
				1
			}
		})
		v:bitmap({
			alpha = 1,
			halign = "scale",
			layer = -1,
			render_template = "VertexColorTexturedBlur3D",
			texture = "guis/textures/test_blur_df",
			valign = "scale",
			w = v:w(),
			h = v:h()
		})
		v:rect({
			alpha = 0.4,
			layer = -1,
			color = Color.black
		})
	end

	WalletGuiObject.set_wallet(self._panel)

	if managers.menu:is_pc_controller() then
		self._legends_panel = self._panel:panel({
			name = "legends_panel",
			w = self._panel:w() * 0.75,
			h = tweak_data.menu.pd2_medium_font_size
		})

		self._legends_panel:set_right(self._panel:w())

		self._legends = {}

		local function new_legend(name, text_string, hud_icon)
			local panel = self._legends_panel:panel({
				visible = false,
				name = name
			})
			local text = panel:text({
				blend_mode = "add",
				text = text_string,
				font = small_font,
				font_size = small_font_size,
				color = tweak_data.screen_colors.text
			})

			make_fine_text(text)

			local text_x = 0
			local center_y = text:center_y()

			if hud_icon and tweak_data.hud_icons[hud_icon] then
				local texture, texture_rect = tweak_data.hud_icons:get_icon_data(hud_icon)
				local icon = panel:bitmap({
					blend_mode = "add",
					h = 23,
					name = "icon",
					w = 17,
					texture = texture,
					texture_rect = texture_rect
				})

				text_x = icon:right() + 2
				center_y = math.max(center_y, icon:center_y())

				icon:set_center_y(center_y)
			end

			text:set_left(text_x)
			text:set_center_y(center_y)
			panel:set_w(text:right())

			self._legends[name] = panel
		end

		new_legend("select", managers.localization:to_upper_text("menu_mouse_select"), "mouse_left_click")
		new_legend("switch", managers.localization:to_upper_text("menu_mouse_switch"), "mouse_scroll_wheel")
	end

	local index_x = node:parameters().data.crew_gui_index_x or 1
	local index_y = node:parameters().data.crew_gui_index_y or 1

	self:select_index(index_x, index_y)

	local back_button = self._panel:text({
		align = "right",
		blend_mode = "add",
		layer = 40,
		name = "back_button",
		vertical = "bottom",
		text = _hu37_gui_localized("hu37_back", "BACK [ESC]"),
		font_size = tweak_data.menu.pd2_large_font_size,
		font = tweak_data.menu.pd2_large_font,
		color = tweak_data.screen_colors.button_stage_3
	})

	make_fine_text(back_button)
	back_button:set_right(self._panel:w())
	back_button:set_bottom(self._panel:h())
	back_button:set_visible(managers.menu:is_pc_controller())

	local back = CrewManagementGuiButton:new(self, callback(self, self, "back_pressed"), true)

	back._panel = back_button
	back._select_col = tweak_data.screen_colors.button_stage_2
	back._normal_col = tweak_data.screen_colors.button_stage_3
	back._selected_changed = CrewManagementGuiTextButton._selected_changed
end

function CrewManagementGui:_setup()
	if alive(self._panel) then
		self._panel:parent():remove(self._panel)
	end
end

function CrewManagementGui:new_row()
	self._items = self._items or {
		self._current_row
	}
	self._current_row = {}

	table.insert(self._items, self._current_row)
end

function CrewManagementGui:add_item(item, no_navigation)
	if no_navigation then
		table.insert(self._buttons_no_nav, item)

		return
	end

	self._current_row = self._current_row or {}
	self._items = self._items or {
		self._current_row
	}

	table.insert(self._current_row, item)
	table.insert(self._buttons, item)

	return {
		#self._current_row,
		#self._items
	}
end

-- Check the actual Diesel database before requesting custom bitmap assets.
local function _hu37_icon_available(texture)
    if not texture or texture == "" then return false end
    if not DB or type(DB.has) ~= "function" or not Idstring then return true end
    local ok, found = pcall(function() return DB:has(Idstring("texture"), Idstring(texture)) end)
    return ok and found == true
end

HenchmenU37 = HenchmenU37 or {}
function HenchmenU37.crew_grid_item_icon(item, texture, rect)
    item.hu37_icon_fallback = item.name_localized
    -- U37 can report a valid DDS entry and nonzero dimensions yet render the
    -- whole atlas transparent. Bypass the native texture slot entirely.
    if HenchmenU37.has_crew_art and HenchmenU37.has_crew_art(item.name) then
        item.hu37_crew_icon = item.name
        item.bitmap_texture = nil
        item.hu37_texture_rect = nil
        return
    end
    if _hu37_icon_available(texture) then
        item.bitmap_texture = texture
        item.hu37_texture_rect = rect
    else
        item.bitmap_texture = nil
        item.hu37_texture_rect = nil
        item.mid_text = {
            noselected_text = item.name_localized, selected_text = item.name_localized,
            noselected_color = tweak_data.screen_colors.button_stage_3,
            selected_color = tweak_data.screen_colors.button_stage_2
        }
    end
end

function CrewManagementGui:_add_bitmap_panel(panel, config, w, h)
	local rtn = panel:panel({
		w = self._item_w,
		h = self._item_h
	})
	-- Position the row before rasterizing art so its screen-pixel alignment
	-- is calculated at the final loadout-row origin.
	rtn:set_center_x(self._item_w / 2)
	rtn:set_y(panel:h())
	local item
	local is_bitmap = false
	local fallback = type(config) == "table" and config.hu37_fallback_text or config
    local armor_id = type(config) == "table" and config.hu37_armor_icon
    local target_h = h or self._image_max_h
    local center_y = rtn:h() / 2
    if armor_id then
        local top = math.min(rtn:h() * 0.3, (small_font_size or 16) + 5)
        local bottom = math.min(4, rtn:h() * 0.05)
        local content_h = math.max(1, rtn:h() - top - bottom)
        target_h = math.min(target_h or content_h, content_h)
        center_y = top + content_h / 2
    end

	if type(config) == "table" and config.hu37_crew_icon and HenchmenU37.create_crew_art then
		item = HenchmenU37.create_crew_art(rtn, config.hu37_crew_icon, math.min(w or self._item_w, h or self._image_max_h or self._item_h) * 0.85)
		if item then is_bitmap = "art" end
	end
	if not item and type(config) == "table" then
		local bitmap_config = {}
		for key, value in pairs(config) do
			if key ~= "hu37_fallback_text" and key ~= "hu37_crew_icon" and key ~= "hu37_armor_icon" then bitmap_config[key] = value end
		end
		if config.hu37_fallback_text == nil then
			item = rtn:bitmap(bitmap_config)
			is_bitmap = fit_texture(item, w, target_h, armor_id)
		elseif _hu37_icon_available(bitmap_config.texture) then
			local ok, result = pcall(function() return rtn:bitmap(bitmap_config) end)
			if ok and result then
				item = result
				is_bitmap = fit_texture(item, w, target_h, armor_id)
			end
		end
		if item and not is_bitmap then
			rtn:remove(item)
			item = nil
		end
	end

	if is_bitmap then
		if is_bitmap ~= "art" then item:set_center(rtn:w() / 2, center_y) end
	else
		item = rtn:text({
			text = type(fallback) == "string" and fallback or managers.localization:text("menu_crew_none"),
			font = medium_font,
			font_size = medium_font_size
		})

		make_fine_text(item)
		if item:w() > self._item_w - 8 and self._item_w > 8 then
			item:set_font_size(item:font_size() * (self._item_w - 8) / item:w())
			make_fine_text(item)
		end
		item:set_center(rtn:w() / 2, rtn:h() / 2)
	end

	panel:set_h(rtn:bottom())

	return rtn, item, is_bitmap
end

-- BEGIN GENERATED ORIGINAL DICE GEOMETRY
-- Original user-supplied dice_icon.dds, exact 8-bit source alpha.
local _hu37_dice_runs = {
    30,5,1,1,4,27,6,1,1,69,28,6,1,1,212,29,6,1,1,242,30,6,1,1,169,31,6,1,1,27,23,7,1,1,46,24,7,1,1,10,26,7,1,1,42,27,7,1,1,239,28,7,3,1,255,31,7,1,1,229,
    32,7,1,1,186,33,7,1,1,88,34,7,1,1,5,22,8,1,1,132,23,8,1,1,238,24,8,1,1,130,26,8,1,1,91,27,8,6,1,255,33,8,1,1,250,34,8,1,1,186,35,8,1,1,125,36,8,1,1,79,
    21,9,1,1,99,22,9,1,1,250,23,9,1,1,255,24,9,1,1,190,26,9,1,1,119,27,9,1,1,254,28,9,2,1,255,30,9,1,1,254,31,9,1,1,178,32,9,1,1,188,33,9,1,1,239,34,9,1,1,255,
    35,9,1,1,254,36,9,1,1,255,37,9,1,1,154,38,9,1,1,70,20,10,1,1,111,21,10,1,1,248,22,10,2,1,255,24,10,1,1,184,25,10,1,2,1,26,10,1,1,94,27,10,2,2,255,29,10,1,1,251,
    30,10,1,1,86,31,10,1,1,2,33,10,1,1,96,34,10,1,1,224,35,10,3,1,255,38,10,1,1,240,39,10,1,1,157,40,10,1,1,79,41,10,1,1,9,19,11,1,1,64,20,11,1,1,251,21,11,3,1,255,
    24,11,1,1,201,26,11,1,1,103,29,11,1,1,254,30,11,1,1,12,34,11,1,1,87,35,11,1,1,246,36,11,4,1,255,40,11,1,1,247,41,11,1,1,224,42,11,1,1,71,43,11,1,1,22,44,11,1,1,14,
    18,12,1,1,26,19,12,1,1,224,20,12,4,1,255,24,12,1,1,208,26,12,1,1,91,27,12,1,1,254,28,12,2,1,255,30,12,1,1,50,34,12,1,1,8,35,12,1,1,123,36,12,8,1,255,44,12,1,1,188,
    45,12,1,1,65,46,12,1,1,5,17,13,1,1,14,18,13,1,1,210,19,13,5,1,255,24,13,1,1,194,25,13,1,1,10,26,13,1,1,64,27,13,3,2,255,30,13,1,1,164,31,13,1,1,21,35,13,1,1,52,
    36,13,9,1,255,45,13,1,1,245,46,13,1,1,166,47,13,1,1,71,17,14,1,1,178,18,14,6,2,255,24,14,1,1,213,25,14,1,1,1,26,14,1,1,66,30,14,1,1,253,31,14,1,1,128,35,14,1,1,95,
    36,14,11,1,255,47,14,1,1,250,48,14,1,1,213,49,14,1,1,114,50,14,1,1,1,16,15,1,1,109,17,15,1,1,253,24,15,1,1,228,26,15,1,1,69,27,15,1,1,248,28,15,3,1,255,31,15,1,1,249,
    32,15,1,1,187,33,15,1,1,94,34,15,1,1,63,35,15,1,1,206,36,15,14,1,255,50,15,1,1,103,15,16,1,1,55,16,16,8,1,255,24,16,1,1,207,25,16,1,1,19,26,16,1,1,47,27,16,17,1,255,
    44,16,1,1,240,45,16,1,1,135,46,16,1,1,103,47,16,1,1,168,48,16,1,1,248,49,16,2,1,255,51,16,1,1,24,14,17,1,1,37,15,17,9,2,255,24,17,1,1,236,26,17,1,1,60,27,17,1,1,253,
    28,17,16,2,255,44,17,1,1,88,48,17,1,1,158,49,17,1,1,251,50,17,1,5,255,51,17,1,1,118,13,18,1,1,49,14,18,1,1,247,24,18,1,1,253,25,18,1,1,11,26,18,1,1,48,27,18,1,1,250,
    44,18,1,1,41,48,18,1,1,31,49,18,1,1,220,51,18,1,1,190,52,18,1,2,1,12,19,1,1,2,13,19,1,1,199,14,19,10,2,255,24,19,1,1,226,25,19,1,1,29,26,19,1,1,20,27,19,12,1,255,
    39,19,1,1,237,40,19,1,1,214,41,19,3,1,255,44,19,1,1,115,48,19,1,1,2,49,19,1,1,168,51,19,1,1,254,12,20,1,1,134,13,20,1,1,254,24,20,1,1,240,25,20,1,1,7,26,20,1,1,37,
    27,20,1,1,243,28,20,9,3,255,37,20,1,1,233,38,20,1,1,36,40,20,1,1,22,41,20,1,1,116,42,20,1,1,250,43,20,1,1,255,44,20,1,1,228,45,20,1,1,85,46,20,1,1,16,49,20,1,1,165,
    51,20,1,1,224,52,20,1,1,23,11,21,1,1,27,12,21,1,1,234,13,21,11,1,255,24,21,1,1,251,25,21,1,1,26,26,21,1,1,33,27,21,1,1,237,37,21,1,1,174,41,21,1,1,4,42,21,1,1,102,
    43,21,2,1,255,45,21,1,1,244,46,21,1,1,160,47,21,1,1,53,48,21,1,1,101,49,21,1,1,238,51,21,1,1,245,52,21,1,1,58,11,22,1,1,104,12,22,5,1,255,17,22,1,1,235,18,22,6,1,255,
    24,22,1,1,201,25,22,1,1,5,26,22,1,1,1,27,22,1,1,254,37,22,1,1,171,42,22,1,1,7,43,22,1,1,253,44,22,8,2,255,52,22,1,1,33,11,23,1,1,175,12,23,3,1,255,15,23,1,1,196,
    16,23,1,1,65,17,23,1,1,32,18,23,1,1,152,19,23,5,1,255,24,23,1,1,221,26,23,1,1,24,27,23,1,1,235,28,23,2,1,255,30,23,1,1,234,31,23,1,1,140,32,23,1,1,81,33,23,1,1,138,
    34,23,1,1,225,35,23,2,1,255,37,23,1,1,249,38,23,1,1,60,43,23,1,1,204,52,23,1,1,69,10,24,1,1,63,11,24,1,1,251,12,24,2,1,255,14,24,1,1,232,15,24,1,1,20,18,24,1,1,37,
    19,24,1,1,227,20,24,4,4,255,24,24,1,1,203,25,24,2,1,15,27,24,1,1,199,28,24,1,1,255,29,24,1,1,253,30,24,1,1,56,34,24,1,1,32,35,24,1,1,244,36,24,2,1,255,38,24,1,1,212,
    39,24,1,1,29,42,24,1,1,12,43,24,1,1,217,44,24,7,1,255,51,24,1,1,254,52,24,1,1,100,10,25,1,1,135,11,25,3,1,255,14,25,1,1,138,18,25,1,1,16,19,25,1,1,197,24,25,1,1,224,
    25,25,1,1,5,27,25,1,1,143,28,25,2,2,255,30,25,1,1,13,35,25,1,1,92,36,25,1,1,244,37,25,2,1,255,39,25,1,1,219,40,25,1,1,131,41,25,1,1,101,42,25,1,1,168,43,25,9,1,255,
    52,25,1,1,129,9,26,1,1,2,10,26,1,1,162,11,26,2,1,255,13,26,1,1,252,14,26,1,1,86,19,26,1,1,191,24,26,1,1,237,25,26,1,1,3,27,26,1,1,79,30,26,1,1,94,35,26,1,1,18,
    36,26,1,1,210,37,26,15,2,255,52,26,1,1,142,53,26,1,1,1,10,27,1,1,198,11,27,3,2,255,14,27,1,1,92,18,27,1,1,74,19,27,1,1,252,24,27,1,1,205,25,27,1,1,13,27,27,1,1,30,
    28,27,1,1,197,29,27,1,1,255,30,27,1,1,198,31,27,1,1,24,36,27,1,1,219,52,27,1,1,178,9,28,1,1,3,10,28,1,1,178,14,28,1,1,154,15,28,1,1,6,17,28,1,1,13,18,28,1,1,236,
    19,28,5,1,255,24,28,1,1,193,28,28,1,1,69,29,28,1,1,250,30,28,1,1,255,31,28,1,1,171,32,28,1,1,10,33,28,1,1,1,35,28,1,1,88,36,28,16,1,255,52,28,1,1,172,10,29,1,1,180,
    11,29,4,1,255,15,29,1,1,175,16,29,1,1,90,17,29,1,1,205,18,29,6,1,255,24,29,1,1,109,28,29,1,1,5,29,29,1,1,150,30,29,2,1,255,32,29,1,1,213,33,29,1,1,208,34,29,1,1,243,
    35,29,9,1,255,44,29,1,1,252,45,29,1,1,189,46,29,1,1,133,47,29,1,1,178,48,29,4,1,255,52,29,1,1,206,53,29,1,1,19,10,30,1,1,202,11,30,13,1,255,24,30,1,1,50,29,30,1,1,13,
    30,30,1,1,154,31,30,13,1,255,44,30,1,1,184,47,30,1,1,7,48,30,1,1,70,49,30,1,1,252,50,30,2,1,255,52,30,1,1,238,53,30,1,1,35,9,31,1,1,6,10,31,1,1,177,11,31,12,1,255,
    23,31,1,1,222,24,31,1,1,5,30,31,1,1,9,31,31,1,1,154,32,31,1,1,234,33,31,11,1,255,44,31,1,1,193,49,31,1,1,129,50,31,3,1,255,53,31,1,1,21,10,32,1,1,204,11,32,11,2,255,
    22,32,1,1,244,23,32,1,1,42,28,32,1,1,1,32,32,1,1,42,33,32,1,1,143,34,32,1,1,229,35,32,9,1,255,44,32,1,1,210,49,32,1,1,45,50,32,1,1,233,51,32,1,2,255,52,32,1,1,254,
    53,32,1,1,69,10,33,1,1,199,22,33,1,1,93,25,33,1,1,25,26,33,1,1,83,27,33,1,1,121,28,33,1,1,131,29,33,1,1,112,30,33,1,1,73,31,33,1,1,20,32,33,1,1,8,34,33,1,1,14,
    35,33,1,1,31,36,33,1,1,161,37,33,1,1,240,38,33,6,1,255,44,33,1,1,254,45,33,1,1,81,49,33,1,1,34,50,33,1,1,245,52,33,1,1,251,53,33,1,1,83,9,34,1,1,6,10,34,1,1,185,
    11,34,10,1,255,21,34,1,1,134,23,34,1,1,2,24,34,1,1,78,25,34,1,1,218,26,34,2,1,255,28,34,1,1,254,29,34,1,1,255,30,34,1,1,250,31,34,1,1,255,32,34,1,1,185,33,34,1,1,69,
    34,34,1,1,15,37,34,1,1,33,38,34,1,1,112,39,34,1,1,219,40,34,5,1,255,45,34,1,1,239,46,34,1,1,91,47,34,1,1,22,48,34,1,1,14,49,34,1,1,187,50,34,3,1,255,53,34,1,1,62,
    10,35,1,1,207,11,35,9,1,255,20,35,1,1,74,22,35,1,1,1,23,35,1,1,116,24,35,1,1,250,25,35,9,1,255,34,35,1,1,186,35,35,1,1,77,36,35,1,1,47,37,35,1,1,4,39,35,1,1,23,
    40,35,1,1,66,41,35,1,1,177,42,35,1,1,254,43,35,3,1,255,46,35,1,1,245,47,35,1,1,251,48,35,5,1,255,53,35,1,1,106,9,36,1,1,2,10,36,1,2,186,11,36,8,1,255,19,36,1,1,119,
    21,36,1,1,3,22,36,1,1,134,23,36,1,1,252,24,36,13,1,255,37,36,1,1,213,38,36,1,1,119,39,36,1,1,27,41,36,1,1,9,42,36,1,1,80,43,36,1,1,91,44,36,1,1,148,45,36,1,1,252,
    46,36,1,1,254,47,36,6,1,255,53,36,1,1,113,9,37,1,1,3,11,37,7,1,255,18,37,1,1,175,19,37,1,1,5,20,37,1,1,8,21,37,1,1,160,22,37,1,1,253,23,37,16,1,255,39,37,1,1,211,
    40,37,1,1,148,41,37,1,1,29,44,37,1,1,2,45,37,1,1,59,46,37,1,1,156,47,37,1,1,252,48,37,4,1,255,52,37,1,1,244,53,37,1,1,28,10,38,1,1,204,11,38,6,1,255,17,38,1,1,188,
    18,38,1,1,5,19,38,1,1,1,20,38,1,1,113,21,38,1,1,253,22,38,19,1,255,41,38,1,1,237,42,38,1,1,155,43,38,1,1,68,44,38,1,1,11,46,38,1,1,6,47,38,1,1,37,48,38,1,1,113,
    49,38,1,1,201,50,38,1,1,253,51,38,1,1,237,52,38,1,1,79,9,39,1,1,3,10,39,1,1,189,11,39,5,1,255,16,39,1,1,227,17,39,1,1,30,19,39,1,1,65,20,39,1,1,251,21,39,22,1,255,
    43,39,1,1,250,44,39,1,1,202,45,39,1,1,164,46,39,1,1,75,49,39,1,1,10,50,39,1,1,25,10,40,1,1,212,11,40,4,1,255,15,40,1,1,229,16,40,1,1,56,18,40,1,1,40,19,40,1,1,236,
    20,40,26,1,255,46,40,1,1,247,47,40,1,1,167,48,40,1,1,111,49,40,1,1,15,9,41,1,1,5,10,41,1,1,219,11,41,3,1,255,14,41,1,1,230,15,41,1,1,47,17,41,1,1,19,18,41,1,1,227,
    19,41,22,1,255,41,41,1,1,237,42,41,1,1,202,43,41,1,1,244,44,41,1,1,234,45,41,4,1,255,49,41,1,1,232,50,41,1,1,61,9,42,1,1,12,10,42,1,1,212,11,42,2,1,255,13,42,1,1,243,
    14,42,1,1,57,16,42,1,1,17,17,42,1,1,209,18,42,22,1,255,40,42,1,1,211,41,42,1,1,40,44,42,1,1,43,45,42,1,1,167,46,42,4,2,255,50,42,1,1,222,9,43,1,1,4,10,43,1,1,236,
    11,43,1,2,255,12,43,1,1,249,13,43,1,1,73,15,43,1,1,11,16,43,1,1,179,17,43,14,1,255,31,43,1,1,229,32,43,1,1,234,33,43,6,1,255,39,43,1,1,250,40,43,1,1,65,45,43,1,1,61,
    50,43,1,1,250,51,43,1,1,11,10,44,1,1,173,12,44,1,1,138,14,44,1,1,22,15,44,1,1,218,16,44,13,1,255,29,44,1,1,234,30,44,1,1,32,31,44,1,1,2,32,44,1,1,22,33,44,1,1,73,
    34,44,1,1,181,35,44,5,1,255,40,44,1,1,58,45,44,1,1,21,46,44,1,1,251,47,44,3,1,255,50,44,1,1,166,51,44,1,1,4,9,45,1,1,1,10,45,1,1,38,11,45,1,1,42,14,45,1,1,181,
    15,45,4,1,255,19,45,1,1,226,20,45,1,1,212,21,45,1,1,240,22,45,1,1,242,23,45,5,1,255,28,45,1,1,254,29,45,1,1,47,35,45,1,1,234,36,45,4,2,255,40,45,1,1,151,44,45,1,1,6,
    45,45,1,1,164,46,45,3,1,255,49,45,1,1,209,50,45,1,1,27,13,46,1,1,111,14,46,3,1,255,17,46,1,1,250,18,46,1,1,94,19,46,1,1,21,20,46,1,1,8,22,46,1,1,64,23,46,1,1,250,
    24,46,5,3,255,29,46,1,1,23,35,46,1,1,205,40,46,1,1,253,41,46,1,1,195,42,46,1,1,113,43,46,1,1,59,44,46,1,1,159,45,46,1,1,251,46,46,2,1,255,48,46,1,1,189,49,46,1,1,12,
    12,47,1,1,10,13,47,1,1,209,14,47,2,2,255,16,47,1,1,249,17,47,1,1,69,23,47,1,1,158,29,47,1,1,112,34,47,1,1,18,35,47,1,1,228,36,47,11,1,255,47,47,1,1,212,48,47,1,1,27,
    12,48,1,1,4,13,48,1,1,251,16,48,1,1,242,17,48,1,1,51,23,48,1,1,86,29,48,1,1,226,30,48,1,1,101,31,48,1,1,46,32,48,1,1,66,33,48,1,1,129,34,48,1,1,207,35,48,11,1,255,
    46,48,1,1,195,47,48,1,1,37,13,49,1,1,190,14,49,3,1,255,17,49,1,1,154,18,49,1,1,18,22,49,1,1,2,23,49,1,1,170,24,49,7,1,255,31,49,1,1,243,32,49,13,1,255,45,49,1,1,213,
    46,49,1,1,24,13,50,1,1,32,14,50,1,1,150,15,50,1,1,254,16,50,1,1,253,17,50,1,1,255,18,50,1,1,212,19,50,1,1,147,20,50,1,1,95,21,50,1,1,50,22,50,1,1,157,23,50,1,1,251,
    24,50,20,1,255,44,50,1,1,198,45,50,1,1,28,15,51,1,1,42,16,51,1,1,124,17,51,1,1,237,18,51,1,1,253,19,51,24,1,255,43,51,1,1,188,44,51,1,1,17,16,52,1,1,1,17,52,1,1,17,
    18,52,1,1,66,19,52,1,1,85,20,52,1,1,185,21,52,21,1,255,42,52,1,1,209,43,52,1,1,20,20,53,1,1,5,21,53,1,1,53,22,53,1,1,100,23,53,1,1,181,24,53,1,1,254,25,53,16,1,255,
    41,53,1,1,186,42,53,1,1,21,23,54,1,1,8,24,54,1,1,58,25,54,1,1,150,26,54,1,1,245,27,54,1,1,243,28,54,11,1,255,39,54,1,1,254,40,54,1,1,135,41,54,1,1,11,25,55,1,1,3,
    26,55,1,1,16,27,55,1,1,57,28,55,1,1,116,29,55,1,1,184,30,55,8,1,255,38,55,1,1,254,39,55,1,1,159,40,55,1,1,4,29,56,1,1,15,30,56,1,1,65,31,56,1,1,129,32,56,1,1,206,
    33,56,4,1,255,37,56,1,1,236,38,56,1,1,120,39,56,1,1,6,32,57,1,1,13,33,57,1,1,74,34,57,1,1,131,35,57,1,1,85,36,57,1,1,101,37,57,1,1,31,
}
-- END GENERATED ORIGINAL DICE GEOMETRY

-- Always draw the actual 64x64 dice source on the row itself. Unlike the
-- optional general crew-art helper, this path cannot degrade into an
-- Automatic character label when a legacy loader or hot reload is present.
local function _hu37_draw_random_dice(row, width, height)
    local size = math.min(width, height)
    local u = size / 64
    local ox, oy = (width - size) / 2, (height - size) / 2
    for i = 1, #_hu37_dice_runs, 5 do
        row:rect({
            x = ox + _hu37_dice_runs[i] * u,
            y = oy + _hu37_dice_runs[i + 1] * u,
            w = _hu37_dice_runs[i + 2] * u,
            h = _hu37_dice_runs[i + 3] * u,
            color = Color.white,
            alpha = _hu37_dice_runs[i + 4] / 255,
            blend_mode = "normal",
            layer = 1
        })
    end
    return row
end

function CrewManagementGui:_populate_character_priority_row(char_panel, char_height)
    local images = {}
    for i = 1, CriminalsManager.MAX_NR_TEAM_AI do
        local character = managers.blackmarket:preferred_henchmen(i)
        local config
        if character then
            config = {texture = _hu37_get_character_icon(managers.blackmarket, character),
                hu37_fallback_text = _hu37_gui_localized("menu_" .. character, character)}
        else
            config = {hu37_crew_icon = "dice"}
        end
        local _, img, kind = self:_add_bitmap_panel_row(char_panel, config, char_height, 64)
        if img and kind == "bitmap" then
            images[#images + 1] = {object = img, size = {img:size()}}
        end
    end
    return images
end

function CrewManagementGui:_add_bitmap_panel_row(panel, config, w, h)
    local rtn = panel:panel({w = w, h = h})
    rtn:set_center_y(panel:h() / 2)
    rtn:set_x(panel:w())
    if config.hu37_crew_icon == "dice" then
        local dice = _hu37_draw_random_dice(rtn, w, h)
        panel:set_w(rtn:right())
        return rtn, dice, "art"
    end
    local item, kind
    if config.hu37_crew_icon and HenchmenU37.create_crew_art then
        item = HenchmenU37.create_crew_art(rtn, config.hu37_crew_icon, math.min(w, h) * 0.9, 1)
        if item then kind = "art" end
    end
    if not item and _hu37_icon_available(config.texture) then
        local ok, bitmap = pcall(function() return rtn:bitmap({texture = config.texture}) end)
        if ok and bitmap then
            if fit_texture(bitmap, w, h or self._image_max_h) then
                item, kind = bitmap, "bitmap"
            else
                rtn:remove(bitmap)
            end
        end
    end
    if not item then
        item = rtn:text({text = config.hu37_fallback_text or "", font = small_font, font_size = small_font_size})
        make_fine_text(item)
        if item:w() > w - 4 then
            item:set_font_size(item:font_size() * math.max(1, w - 4) / item:w())
            make_fine_text(item)
        end
        kind = "text"
    end
    if kind ~= "art" then item:set_center(rtn:w() / 2, rtn:h() / 2) end
    panel:set_w(rtn:right())
    return rtn, item, kind
end

function CrewManagementGui:create_mask_button(panel, index)
	local loadout = managers.blackmarket:henchman_loadout(index)
	local character = self:_hu37_get_henchmen_character(index) or managers.blackmarket:preferred_henchmen(index)
	local texture = self:_hu37_get_mask_icon(loadout.mask, character)
	local text = loadout.mask_slot and managers.blackmarket:get_mask_name_by_category_slot("masks", loadout.mask_slot) or _hu37_gui_localized("hu37_default_mask", "Default mask")
	if type(text) ~= "string" or text:sub(1,7) == "ERROR: " then text = _hu37_gui_localized("hu37_unknown_mask", "Unknown mask") end
	local cat_text = managers.localization:to_upper_text("bm_menu_masks")

	return CrewManagementGuiLoadoutItem:new(self, panel, texture and {
		texture = texture
	} or text, text, cat_text, callback(self, self, "open_mask_category_menu", index), callback(self, self, "previous_mask", index), callback(self, self, "next_mask", index))
end

function CrewManagementGui:create_weapon_button(panel, index)
	local loadout = managers.blackmarket:henchman_loadout(index)
	local data = managers.blackmarket:get_crafted_category_slot("primaries", loadout.primary_slot) or {}
	local texture, rarity
	if data.weapon_id then texture, rarity = _hu37_get_weapon_icon(managers.blackmarket, data.weapon_id, data.cosmetics) end
	local text = loadout.primary_slot and managers.blackmarket:get_weapon_name_by_category_slot("primaries", loadout.primary_slot) or nil
	if not loadout.primary_slot and HenchmenU37 and HenchmenU37.get_default_weapon_id then
		local weapon_id = HenchmenU37.get_default_weapon_id(self:_hu37_get_henchmen_character(index))
		if weapon_id then
			texture, rarity = _hu37_get_weapon_icon(managers.blackmarket, weapon_id)
			local td = tweak_data.weapon[weapon_id]
			text = td and _hu37_gui_localized(td.name_id, _hu37_gui_localized("hu37_default_weapon", "Default AI weapon"))
		end
	end
	if not text or text == "" or string.sub(text,1,7) == "ERROR: " then text = _hu37_gui_localized("hu37_default_weapon", "Default AI weapon") end
	local cat_text = managers.localization:to_upper_text("bm_menu_primaries")
	local item = CrewManagementGuiLoadoutItem:new(self, panel, texture and {
		layer = 1,
		texture = texture
	} or managers.localization:to_upper_text("menu_crew_defualt"), text, cat_text, callback(self, self, "open_weapon_menu", {
		"primaries",
		index
	}), callback(self, self, "previous_weapon_category", index), callback(self, self, "next_weapon_category", index))

	if rarity then
		local rare_item = item._panel:bitmap({
			blend_mode = "add",
			layer = 0,
			texture = rarity
		})

		fit_texture(rare_item, item._panel:size())
		rare_item:set_world_center(item._panel:world_center())
	end

	return item
end

function CrewManagementGui:create_ability_button(panel, index)
	local loadout = managers.blackmarket:henchman_loadout(index)
	local data = tweak_data.upgrades.crew_ability_definitions[loadout.ability]
	local cat_text = managers.localization:to_upper_text("bm_menu_ability")
	local texture, texture_rect, text

	if data then
		texture, texture_rect = tweak_data.hud_icons:get_icon_data(data.icon)
		text = _hu37_gui_localized(data.name_id, _hu37_gui_localized("hu37_unknown_ability", "Unknown ability"))
	else
		texture = HenchmenU37 and HenchmenU37.crew_empty_icon or nil
		text = managers.localization:to_upper_text("menu_loadout_empty")
	end

	local art_id = data and loadout.ability or "empty"
	local has_art = HenchmenU37.has_crew_art and HenchmenU37.has_crew_art(art_id)
	return CrewManagementGuiLoadoutItem:new(self, panel, (texture or has_art) and {
		texture = texture,
		texture_rect = texture_rect,
		hu37_crew_icon = has_art and art_id or nil,
		hu37_fallback_text = text
	} or text, text, cat_text, callback(self, self, "open_ability_menu", index), callback(self, self, "previous_ability", index), callback(self, self, "next_ability", index))
end

function CrewManagementGui:create_skill_button(panel, index)
	local loadout = managers.blackmarket:henchman_loadout(index)
	local data = tweak_data.upgrades.crew_skill_definitions[loadout.skill]
	local cat_text = managers.localization:to_upper_text("bm_menu_skill")
	local texture, texture_rect, text

	if data then
		texture, texture_rect = tweak_data.hud_icons:get_icon_data(data.icon)
		text = _hu37_gui_localized(data.name_id, _hu37_gui_localized("hu37_unknown_skill", "Unknown skill"))
	else
		texture = HenchmenU37 and HenchmenU37.crew_empty_icon or nil
		text = managers.localization:to_upper_text("menu_loadout_empty")
	end

	local art_id = data and loadout.skill or "empty"
	local has_art = HenchmenU37.has_crew_art and HenchmenU37.has_crew_art(art_id)
	return CrewManagementGuiLoadoutItem:new(self, panel, (texture or has_art) and {
		texture = texture,
		texture_rect = texture_rect,
		hu37_crew_icon = has_art and art_id or nil,
		hu37_fallback_text = text
	} or text, text, cat_text, callback(self, self, "open_skill_menu", {
		"skill",
		index
	}), callback(self, self, "previous_skill", index), callback(self, self, "next_skill", index))
end

function CrewManagementGui:create_suit_button(panel, index)
    -- Update 37.1 has no player-style system. Its AI appearance is represented
    -- by the armor model sequence stored in the Henchman profile.
    local loadout = managers.blackmarket:henchman_loadout(index)
    local armor_id = loadout.armor_variant or "level_1"
    local armor_data = tweak_data.blackmarket and tweak_data.blackmarket.armors and tweak_data.blackmarket.armors[armor_id]
    if not armor_data or not armor_data.sequence then
        armor_id = "level_1"
        armor_data = tweak_data.blackmarket and tweak_data.blackmarket.armors and tweak_data.blackmarket.armors[armor_id]
    end
    local name = _hu37_gui_localized(armor_data and armor_data.name_id, armor_id)
    local category_text = _hu37_gui_localized("hu37_armor_slot", "ARMOR MODEL")
    local texture = "guis/textures/pd2/blackmarket/icons/armors/" .. tostring(armor_id)

    return CrewManagementGuiLoadoutItem:new(self, panel, {
        layer = 1,
        texture = texture,
        hu37_armor_icon = armor_id,
        hu37_fallback_text = name
    }, name, category_text, callback(self, self, "open_suit_menu", index), callback(self, self, "previous_suit", index), callback(self, self, "next_suit", index))
end
function CrewManagementGui:close()
	-- Close wallet while its parent is still alive; calling it after removal
	-- can fault and leave stale wallet references on the next open.
	if WalletGuiObject and WalletGuiObject.close_wallet then WalletGuiObject.close_wallet(self._panel) end
	if alive(self._panel) then self._panel:parent():remove(self._panel) end
	if CrewManagementGui.panel_crash_protection == self._panel then CrewManagementGui.panel_crash_protection = nil end
	self._panel = nil
	_hu37_verify_crew_loadout()
end

function CrewManagementGui:back_pressed()
	local system = managers.system_menu
	if system and system:is_active() and not system:is_closing() then return true end
	if self._hu37_renaming and type(self._hu37_rename_cancel) == "function" then self:_hu37_rename_cancel(); return true end
	if self._hu37_back_pending then return true end
	self._hu37_back_pending = true
	managers.menu:back(true)
	return true
end

function CrewManagementGui:create_button(panel, string, func)
	local btn = {
		panel = panel:panel(),
		trigger = func
	}
	local text = btn.panel:text({
		text = string,
		font_size = medium_font_size,
		font = medium_font
	})

	make_fine_text(text)
	btn.panel:set_size(text:size())
	btn.panel:set_y(panel:h())
	panel:set_h(btn.panel:bottom())

	return btn
end

function CrewManagementGui:show_help_dialog()
	local dialog_data = {}

	dialog_data.title = managers.localization:text("dialog_crew_loadout_help_title")
	dialog_data.text = managers.localization:text("dialog_crew_loadout_help_text")
	dialog_data.type = "help_dialog"

	local ok_button = {}

	ok_button.text = managers.localization:text("dialog_ok")
	dialog_data.button_list = {
		ok_button
	}

	managers.system_menu:show(dialog_data)
end

local function adapt_text_width(text_item, target_w)
	target_w = target_w or text_item:w()

	make_fine_text(text_item)

	if target_w < text_item:w() then
		text_item:set_font_size(text_item:font_size() * (target_w / text_item:w()))
		make_fine_text(text_item)
	end
end

CrewManagementGuiButton = CrewManagementGuiButton or class()

function CrewManagementGuiButton:init(parent, func, no_navigation)
	self._parent = parent
	self._func = func
	self._no_navigation = not not no_navigation
	self._enabled = true
	self.legends = {
		"select"
	}
	self._pos = parent:add_item(self, no_navigation)
end

function CrewManagementGuiButton:trigger(...)
	managers.menu_component:post_event("menu_enter")

	if self._func then
		self._func(...)
	end
end

function CrewManagementGuiButton:previous_page(...)
	return
end

function CrewManagementGuiButton:next_page(...)
	return
end

function CrewManagementGuiButton:set_selected(state)
	if state and not self._enabled and not self._no_navigation then
		self._parent:select(self._select_instead)

		return
	end

	if self._selected == state then
		return
	end

	self._selected = state

	local _ = self._selected_changed and self:_selected_changed(state)
	local _ = state and managers.menu_component:post_event("highlight")
end

function CrewManagementGuiButton:select_instead(item)
	self._select_instead = item

	if self._selected and self._select_instead then
		self._parent:select(self._select_instead)
	end
end

function CrewManagementGuiButton:inside(x, y)
	if self._no_navigation then
		return self._panel:inside(x, y)
	end

	return self._enabled and self._panel and self._panel:inside(x, y)
end

function CrewManagementGuiButton:set_enabled(state)
	self._enabled = state

	local _ = self._item and self._item:set_color(state and Color.white or Color.black)

	if not state and self._selected then
		self._parent:select(self._select_instead)
	end
end

function CrewManagementGuiButton:_selected_changed(state)
	local _ = self._select_panel and self._select_panel:set_visible(state)
end

CrewManagementGuiLoadoutItem = CrewManagementGuiLoadoutItem or class(CrewManagementGuiButton)

function CrewManagementGuiLoadoutItem:init(parent, panel, texture, select_text, unselect_text, func_trigger, func_up, func_down)
	CrewManagementGuiLoadoutItem.super.init(self, parent, func_trigger)

	local is_bitmap
	self._panel, self._item, is_bitmap = parent:_add_bitmap_panel(panel, texture)
	self._func_up = func_up
	self._func_down = func_down

	if func_up and func_down then
		table.insert(self.legends, 1, "switch")
	end

	if is_bitmap == "art" then
		-- Native panel children do not resize with the parent panel; keep
		-- the art stable while the selection frame and label update normally.
		self._hu37_static_art = true
	elseif is_bitmap then
		self._anim_full_size = {
			self._item:size()
		}
		self._select_anim = select_anim
		self._unselect_anim = unselect_anim
	else
		self._anim_full_size = self._item:font_size()
		self._select_anim = select_anim_text
		self._unselect_anim = unselect_anim_text
	end

	self._category_text = self._panel:text({
		x = 4,
		y = 2,
		text = unselect_text,
		font = small_font,
		font_size = small_font_size,
		color = tweak_data.screen_colors.button_stage_3:with_alpha(0.25)
	})
	self._item_text = self._panel:text({
		x = 4,
		y = 2,
		text = select_text,
		font = small_font,
		font_size = small_font_size
	})

	adapt_text_width(self._item_text, self._panel:w() - 8)
	adapt_text_width(self._category_text, self._panel:w() - 8)

	self._select_panel = BoxGuiObject:new(self._panel, {
		sides = {
			2,
			2,
			2,
			2
		}
	})

	self:_selected_changed(false, true)
end

function CrewManagementGuiLoadoutItem:_selected_changed(state, instant)
	if not self._hu37_static_art then
		self._item:animate(state and self._select_anim or self._unselect_anim, self._anim_full_size, instant)
	end
	self._category_text:set_visible(not state)
	self._item_text:set_visible(state)
	self._select_panel:set_visible(state)
end

function CrewManagementGuiLoadoutItem:previous_page(...)
	managers.menu_component:post_event("menu_enter")

	if self._func_up then
		self._func_up(...)
	end
end

function CrewManagementGuiLoadoutItem:next_page(...)
	managers.menu_component:post_event("menu_enter")

	if self._func_down then
		self._func_down(...)
	end
end

CrewManagementGuiTextButton = CrewManagementGuiTextButton or class(CrewManagementGuiButton)

function CrewManagementGuiTextButton:init(parent, panel, text, func)
	CrewManagementGuiTextButton.super.init(self, parent, func, true)

	self._select_col = tweak_data.screen_colors.button_stage_2
	self._normal_col = tweak_data.screen_colors.button_stage_3
	self._panel = panel:text({
		text = text,
		font = small_font,
		font_size = small_font_size,
		color = self._normal_col
	})

	make_fine_text(self._panel)
	self._panel:set_left(panel:w())
	panel:set_w(self._panel:right())
end

function CrewManagementGuiTextButton:_selected_changed(state)
	self._panel:set_color(state and self._select_col or self._normal_col)
end

function CrewManagementGui:mouse_pressed(button, x, y)
	if button ~= Idstring("0") then
		return
	end

	for k, v in pairs(self._buttons_no_nav or {}) do
		if v:inside(x, y) then
			v:trigger()
			return true
		end
	end

	for k, v in pairs(self._buttons) do
		if v:inside(x, y) then
			v:trigger()

			break
		end
	end
end

function CrewManagementGui:mouse_wheel_up(x, y)
	if self._selected_btn and self._selected_btn:inside(x, y) then
		self._selected_btn:previous_page()
	end
end

function CrewManagementGui:mouse_wheel_down(x, y)
	if self._selected_btn and self._selected_btn:inside(x, y) then
		self._selected_btn:next_page()
	end
end

function CrewManagementGui:next_page()
	if self._selected_btn then
		self._selected_btn:next_page()
	end
end

function CrewManagementGui:previous_page()
	if self._selected_btn then
		self._selected_btn:previous_page()
	end
end

function CrewManagementGui:mouse_moved(o, x, y)
	local hover_icon

	for k, v in pairs(self._buttons_no_nav or {}) do
		local inside = v:inside(x, y)

		v:set_selected(inside)

		hover_icon = hover_icon or inside
	end

	for k, v in pairs(self._buttons) do
		if v:inside(x, y) then
			self:select(v)

			return true, "link"
		end
	end

	if hover_icon then
		return true, "link"
	end
end

function CrewManagementGui:special_btn_pressed(button)
	if Idstring("menu_respec_tree") == button then
		self:show_help_dialog()
	end
end

function CrewManagementGui:move_left()
	self:move_selection(-1, 0)
end

function CrewManagementGui:move_right()
	self:move_selection(1, 0)
end

function CrewManagementGui:move_up()
	self:move_selection(0, -1)
end

function CrewManagementGui:move_down()
	self:move_selection(0, 1)
end

function CrewManagementGui:move_selection(dx, dy)
	if not self._selected_btn then
		self:select_index(1, 1)

		return
	end

	local pos = self._selected_btn._pos

	self:select_index(pos[1] + dx, pos[2] + dy)
end

function CrewManagementGui:confirm_pressed()
	if self._selected_btn then
		self._selected_btn:trigger()
	end
end

function CrewManagementGui:input_focus()
	return alive(self._panel) and self._panel:visible() and 1
end

function CrewManagementGui:select_index(x, y, no_backup)
	y = self._items and math.clamp(y, 1, #self._items)

	local item = self._items[y]

	x = item and math.clamp(x, 1, #item)
	item = item and item[x]

	local _ = item and self:select(item)
end

function CrewManagementGui:select(btn, no_backup)
	if btn and btn._no_navigation then
		print(debug.traceback())
	end

	if btn ~= self._selected_btn then
		local _ = self._selected_btn and self._selected_btn:set_selected(false)

		self._selected_btn = btn

		local _ = btn and btn:set_selected(true)

		if self._selected_btn then
			self._node:parameters().data.crew_gui_index_x = self._selected_btn._pos[1]
			self._node:parameters().data.crew_gui_index_y = self._selected_btn._pos[2]

			if managers.menu:is_pc_controller() then
				for name, panel in pairs(self._legends) do
					panel:set_visible(table.contains(self._selected_btn.legends, name))
				end

				local prev_legend

				for _, legend in ipairs(self._selected_btn.legends) do
					self._legends[legend]:set_right(prev_legend and prev_legend:left() - 10 or self._legends_panel:w())

					prev_legend = self._legends[legend]
				end
			else
				local legends_mutable = self._node:legends()

				table.remove_condition(legends_mutable, function(x)
					return x.string_id == "menu_legend_select"
				end)
				table.remove_condition(legends_mutable, function(x)
					return x.string_id == "menu_legend_switch"
				end)

				for _, legend in ipairs(self._selected_btn.legends) do
					table.insert(legends_mutable, 1, {
						string_id = "menu_legend_" .. legend
					})
				end

				managers.menu:active_menu().renderer:active_node_gui():_create_legends(self._node)
			end
		end

		if not self._selected_btn and not no_backup then
			self:select_index(1, 1, true)
		end
	end
end

function CrewManagementGui:open_weapon_menu(params)
	self:open_weapon_category_menu(unpack(params))
end

function CrewManagementGui:create_pages(new_node_data, params, identifier, selected_slot, rows, columns, max_pages, name_id)
	local category = new_node_data.category

	rows = rows or 3
	columns = columns or 3
	max_pages = max_pages or 8

	local items_per_page = rows * columns
	local item_data
	local selected_tab = 1

	for page = 1, max_pages do
		local index = 1
		local start_i = 1 + items_per_page * (page - 1)

		item_data = {}

		for i = start_i, items_per_page * page do
			item_data[index] = i
			index = index + 1

			if i == selected_slot then
				selected_tab = page
			end
		end

		local name_localized = managers.localization:to_upper_text(name_id or "bm_menu_page", {
			page = tostring(page)
		})

		table.insert(new_node_data, {
			allow_preview = true,
			prev_node_data = false,
			name = category,
			category = category,
			start_i = start_i,
			name_localized = name_localized,
			on_create_func = callback(self, self, "populate_" .. category, params),
			on_create_data = item_data,
			identifier = (BlackMarketGui and BlackMarketGui.identifiers and BlackMarketGui.identifiers[identifier]) or Idstring(identifier or "custom"),
			override_slots = {
				columns,
				rows
			}
		})
	end

	return selected_tab
end

function CrewManagementGui:open_custom_menu(params, category, custom_w, custom_h)
	local new_node_data = {
		category = category
	}
	local selected_tab = self:create_pages(new_node_data, params, "custom", nil, custom_w or 4, custom_h or 4, 1)

	new_node_data.can_move_over_tabs = false
	new_node_data.selected_tab = selected_tab
	new_node_data.scroll_tab_anywhere = false
	new_node_data.hide_detection_panel = true
	new_node_data.custom_callback = {
		custom_select = callback(self, self, "select_" .. category, params),
		custom_unselect = callback(self, self, "select_" .. category, params)
	}

	function new_node_data.custom_update_text_info(data, updated_texts, gui)
		updated_texts[1].text = data.name_localized
		updated_texts[2].text = managers.localization:text(data.name_id .. "_desc", tweak_data.upgrades.crew_descs[data.name]) or ""

		if data.unlocked then
			updated_texts[3].text = data.equipped_by and managers.localization:text("menu_data_crew_equipped_by", {
				equipped_by = tostring(data.equipped_by)
			}) or ""
		else
			updated_texts[3].text = data.lock_text
		end
	end

	new_node_data.topic_id = "bm_menu_" .. category
	new_node_data.topic_params = {
		weapon_category = managers.localization:text("bm_menu_" .. category)
	}

	self:_hu37_open_inventory(new_node_data)
end

function CrewManagementGui:open_ability_menu(henchman_index)
	self:open_custom_menu(henchman_index, "ability")
end

local function cycle_crew_item(gui, index, category, choices, direction)
    local bm = managers.blackmarket
    local current = bm:henchman_loadout(index)[category]
    local position = direction > 0 and 0 or #choices + 1
    for i, name in ipairs(choices) do
        if name == current then position = i; break end
    end
    local assigned = gui:_create_member_loadout_map(category)
    local choice
    for i = position + direction, direction > 0 and #choices or 1, direction do
        local name = choices[i]
        if not assigned[name] and _hu37_crew_blackmarket_boolean("is_crew_item_unlocked", name) then
            choice = name
            break
        end
    end
    if bm["set_henchman_" .. category](bm, index, choice) then gui:reload() end
end

function CrewManagementGui:previous_ability(index)
    cycle_crew_item(self, index, "ability", crew_abilities, -1)
end

function CrewManagementGui:next_ability(index)
    cycle_crew_item(self, index, "ability", crew_abilities, 1)
end

function CrewManagementGui:open_skill_menu(params)
    self:open_custom_menu(params, "skill")
end

function CrewManagementGui:previous_skill(index)
    cycle_crew_item(self, index, "skill", crew_skills, -1)
end

function CrewManagementGui:next_skill(index)
    cycle_crew_item(self, index, "skill", crew_skills, 1)
end

function CrewManagementGui:open_character_menu(henchman_index)
	local category = "characters"
	local new_node_data = {
		category = category
	}
	local selected_tab = self:create_pages(new_node_data, henchman_index, "custom", nil, 3, 6, 1)

	new_node_data.can_move_over_tabs = true
	new_node_data.selected_tab = selected_tab
	new_node_data.scroll_tab_anywhere = false
	new_node_data.hide_detection_panel = true
	new_node_data.custom_callback = {
		custom_select = callback(self, self, "select_characters"),
		custom_unselect = callback(self, self, "select_characters"),
		c_clear_slots = callback(self, self, "clear_character_order")
	}

	function new_node_data.custom_update_text_info(data, updated_texts, gui)
		updated_texts[1].text = data.name_localized
		updated_texts[4].text = managers.localization:text(data.name .. "_desc")

		if not data.unlocked then
			updated_texts[3].text = managers.localization:text(data.dlc_locked)
		end
	end

	new_node_data.topic_id = "bm_menu_crew_characters"
	new_node_data.topic_params = {
		weapon_category = managers.localization:text("bm_menu_" .. category) .. " " .. tostring(henchman_index)
	}

	self:_hu37_open_inventory(new_node_data)
end

function CrewManagementGui:_create_member_loadout_map(member_name)
	local rtn = {}

	for i = 1, CriminalsManager.MAX_NR_TEAM_AI do
		local loadout = managers.blackmarket:henchman_loadout(i)
		local val = loadout[member_name]

		if val then
			rtn[val] = i
		end
	end

	return rtn
end

function CrewManagementGui:open_weapon_category_menu(category, henchman_index)
	local loadout = managers.blackmarket:henchman_loadout(henchman_index)
	local new_node_data = {
		category = category
	}
	local selected_tab = self:create_pages(new_node_data, henchman_index, "weapon", loadout.primary_slot, tweak_data.gui.WEAPON_ROWS_PER_PAGE, tweak_data.gui.WEAPON_COLUMNS_PER_PAGE, tweak_data.gui.MAX_WEAPON_PAGES)

	new_node_data.can_move_over_tabs = true
	new_node_data.selected_tab = selected_tab
	new_node_data.scroll_tab_anywhere = true
	new_node_data.hide_detection_panel = true
	new_node_data.custom_callback = {
		w_equip = callback(self, self, "select_weapon", henchman_index),
		w_unequip = callback(self, self, "select_weapon", henchman_index),
		ew_buy = callback(self, self, "buy_new_weapon")
	}
	new_node_data.topic_id = "bm_menu_" .. category
	new_node_data.topic_params = {
		weapon_category = managers.localization:text("bm_menu_weapons")
	}
	new_node_data.search_box_disconnect_callback_name = "on_search_item"

	self:_hu37_open_inventory(new_node_data)
end

function CrewManagementGui:previous_weapon_category(henchman_index)
    local loadout = managers.blackmarket:henchman_loadout(henchman_index)
    local max_slots = tweak_data.gui.MAX_WEAPON_SLOTS or 72
    local slot = loadout.primary_slot and loadout.primary_slot - 1 or max_slots
    while slot >= 1 do
        local crafted = managers.blackmarket:get_crafted_category_slot("primaries", slot)
        local weapon = crafted and tweak_data.weapon[crafted.weapon_id]
        if crafted and weapon and _hu37_crew_blackmarket_boolean("is_weapon_category_allowed_for_crew", weapon.category or (weapon.categories and weapon.categories[1])) then
            if managers.blackmarket:set_henchman_weapon(henchman_index, "primaries", slot) then return self:reload() end
        end
        slot = slot - 1
    end
    managers.blackmarket:set_henchman_weapon(henchman_index, "primaries", nil)
    return self:reload()
end
function CrewManagementGui:next_weapon_category(henchman_index)
    local loadout = managers.blackmarket:henchman_loadout(henchman_index)
    local max_slots = tweak_data.gui.MAX_WEAPON_SLOTS or 72
    local slot = loadout.primary_slot and loadout.primary_slot + 1 or 1
    while slot <= max_slots do
        local crafted = managers.blackmarket:get_crafted_category_slot("primaries", slot)
        local weapon = crafted and tweak_data.weapon[crafted.weapon_id]
        if crafted and weapon and _hu37_crew_blackmarket_boolean("is_weapon_category_allowed_for_crew", weapon.category or (weapon.categories and weapon.categories[1])) then
            if managers.blackmarket:set_henchman_weapon(henchman_index, "primaries", slot) then return self:reload() end
        end
        slot = slot + 1
    end
    managers.blackmarket:set_henchman_weapon(henchman_index, "primaries", nil)
    return self:reload()
end
function CrewManagementGui:open_mask_category_menu(henchman_index)
	local loadout = managers.blackmarket:henchman_loadout(henchman_index)

	loadout.mask_slot = loadout.mask_slot or 1

	local new_node_data = {
		category = "masks"
	}
	local selected_tab = self:create_pages(new_node_data, henchman_index, "mask", loadout.mask_slot, tweak_data.gui.MASK_ROWS_PER_PAGE, tweak_data.gui.MASK_COLUMNS_PER_PAGE, tweak_data.gui.MAX_MASK_PAGES)

	new_node_data.can_move_over_tabs = true
	new_node_data.selected_tab = selected_tab
	new_node_data.scroll_tab_anywhere = true
	new_node_data.hide_detection_panel = true
	new_node_data.character_id = self:_hu37_get_henchmen_character(henchman_index) or managers.blackmarket:preferred_henchmen(henchman_index)
	new_node_data.custom_callback = {
		m_equip = callback(self, self, "select_mask", henchman_index)
	}
	new_node_data.topic_id = "bm_menu_masks"
	new_node_data.topic_params = {
		weapon_category = managers.localization:text("bm_menu_masks")
	}
	new_node_data.search_box_disconnect_callback_name = "on_search_item"

	self:_hu37_open_inventory(new_node_data)
end

function CrewManagementGui:previous_mask(henchman_index)
	local loadout = managers.blackmarket:henchman_loadout(henchman_index)
	local equipped_slot = loadout.mask_slot or 1
	local max_slots = tweak_data.gui.MAX_MASK_SLOTS or 72
	local crafted_masks = Global.blackmarket_manager.crafted_items.masks
	local crafted

	for slot = equipped_slot - 1, 1, -1 do
		crafted = crafted_masks[slot]

		if crafted and _hu37_crew_blackmarket_boolean("crafted_mask_unlocked", slot) then
			return self:select_mask(henchman_index, {
				name = crafted.mask_id,
				slot = slot
			}, self)
		end
	end

	for slot = max_slots, equipped_slot + 1, -1 do
		crafted = crafted_masks[slot]

		if crafted and _hu37_crew_blackmarket_boolean("crafted_mask_unlocked", slot) then
			return self:select_mask(henchman_index, {
				name = crafted.mask_id,
				slot = slot
			}, self)
		end
	end
end

function CrewManagementGui:next_mask(henchman_index)
	local loadout = managers.blackmarket:henchman_loadout(henchman_index)
	local equipped_slot = loadout.mask_slot or 1
	local max_slots = tweak_data.gui.MAX_MASK_SLOTS or 72
	local crafted_masks = Global.blackmarket_manager.crafted_items.masks
	local crafted

	for slot = equipped_slot + 1, max_slots do
		crafted = crafted_masks[slot]

		if crafted and _hu37_crew_blackmarket_boolean("crafted_mask_unlocked", slot) then
			loadout.mask = crafted.mask_id
			loadout.mask_slot = slot

			return self:reload()
		end
	end

	for slot = 1, equipped_slot - 1 do
		crafted = crafted_masks[slot]

		if crafted and _hu37_crew_blackmarket_boolean("crafted_mask_unlocked", slot) then
			loadout.mask = crafted.mask_id
			loadout.mask_slot = slot

			return self:reload()
		end
	end
end

function CrewManagementGui:open_suit_menu(henchman_index)
    local loadout = managers.blackmarket:henchman_loadout(henchman_index)
    local node_data = {category = "armor_variants"}
    local selected_tab = self:create_pages(node_data, henchman_index, "custom", 1, 3, 3, 1, "hu37_armor_slot")

    node_data.can_move_over_tabs = false
    node_data.selected_tab = selected_tab or 1
    node_data.scroll_tab_anywhere = false
    node_data.hide_detection_panel = true
    node_data.character_id = self._hu37_get_henchmen_character and self:_hu37_get_henchmen_character(henchman_index) or managers.blackmarket:preferred_henchmen(henchman_index)
    node_data.custom_callback = {
        custom_select = callback(self, self, "select_armor_variant", henchman_index),
        custom_unselect = callback(self, self, "select_armor_variant", henchman_index)
    }
    node_data.topic_id = "hu37_armor_slot"
    node_data.topic_params = {weapon_category = _hu37_gui_localized("hu37_armor_slot", "Armor model")}

    if managers.menu_scene and type(managers.menu_scene.remove_item) == "function" then
        pcall(managers.menu_scene.remove_item, managers.menu_scene)
    end
    if managers.menu_scene and type(managers.menu_scene.set_henchmen_player_override) == "function" then
        pcall(managers.menu_scene.set_henchmen_player_override, managers.menu_scene, henchman_index)
    end
    self:_hu37_open_inventory(node_data)
end
function CrewManagementGui:previous_suit(henchman_index)
    local ids = _hu37_get_armor_ids(true)
    if #ids == 0 then return end
    local loadout = managers.blackmarket:henchman_loadout(henchman_index)
    local current = loadout.armor_variant or "level_1"
    local position = 1
    for i, armor_id in ipairs(ids) do
        if armor_id == current then position = i; break end
    end
    local next_id = ids[position - 1] or ids[#ids]
    if next_id and next_id ~= current and managers.blackmarket.set_henchman_armor_variant then
        local ok = managers.blackmarket:set_henchman_armor_variant(henchman_index, next_id)
        if ok then return self:reload() end
    end
end
function CrewManagementGui:next_suit(henchman_index)
    local ids = _hu37_get_armor_ids(true)
    if #ids == 0 then return end
    local loadout = managers.blackmarket:henchman_loadout(henchman_index)
    local current = loadout.armor_variant or "level_1"
    local position = 0
    for i, armor_id in ipairs(ids) do
        if armor_id == current then position = i; break end
    end
    local next_id = ids[position % #ids + 1]
    if next_id and next_id ~= current and managers.blackmarket.set_henchman_armor_variant then
        local ok = managers.blackmarket:set_henchman_armor_variant(henchman_index, next_id)
        if ok then return self:reload() end
    end
end
function CrewManagementGui:open_suit_customize_menu(henchman_index, data)
    -- Update 37.1 AI mannequins use armor sequences instead of modern player styles.
    return self:open_suit_menu(henchman_index)
end

function CrewManagementGui:populate_primaries(index, data, gui)
    gui = gui or (managers.menu_component and managers.menu_component._blackmarket_gui)
    if not gui or type(gui.populate_weapon_category) ~= "function" then return end
    gui:populate_weapon_category("primaries", data)
    local loadout = managers.blackmarket:henchman_loadout(index)
    for _, item in ipairs(data) do
        item.buttons = {}
        item.equipped = item.slot and loadout.primary_slot == item.slot or false
        local weapon_tweak = item.name and tweak_data.weapon[item.name]
        local supported = weapon_tweak and _hu37_crew_blackmarket_boolean("is_weapon_category_allowed_for_crew", weapon_tweak.category or (weapon_tweak.categories and weapon_tweak.categories[1]))
        if item.slot and item.name ~= "empty" and item.unlocked and supported
            and _hu37_crew_blackmarket_boolean("henchman_weapon_unlocked", item.name) then
            table.insert(item.buttons, item.equipped and "w_unequip" or "w_equip")
        elseif item.slot and item.name ~= "empty" and supported and item.unlocked
            and not _hu37_crew_blackmarket_boolean("henchman_weapon_unlocked", item.name) then
            item.unlocked = false
            item.lock_texture = item.lock_texture or "guis/textures/pd2/lock_level"
        elseif item.slot and item.name ~= "empty" and not supported then
            item.unlocked = false
            item.lock_texture = "guis/textures/pd2/lock_incompatible"
            item.lock_text = _hu37_gui_localized("menu_data_crew_not_allowed", "Not compatible with AI crew")
        end
        item.comparision_data = nil
        item.mini_icons = nil
    end
end
function CrewManagementGui:populate_buy_weapon(gui, data)
	gui:populate_buy_weapon(data)

	for _, data in ipairs(data) do
		local weapon_data = tweak_data.weapon[data.name]

		if data.name ~= "" and weapon_data and not _hu37_crew_blackmarket_boolean("is_weapon_category_allowed_for_crew", weapon_data.category or (weapon_data.categories and weapon_data.categories[1])) then
			data.buttons = {}
			data.unlocked = false
			data.lock_texture = "guis/textures/pd2/lock_incompatible"
			data.lock_text = managers.localization:text("menu_data_crew_not_allowed")
		end
	end
end

function CrewManagementGui:populate_masks(index, data, gui)
    gui = gui or (managers.menu_component and managers.menu_component._blackmarket_gui)
    if not gui or type(gui.populate_masks) ~= "function" then return end
    gui:populate_masks(data)
    local loadout = managers.blackmarket:henchman_loadout(index)
    for _, item in ipairs(data) do
        item.buttons = {}
        item.equipped = item.slot and loadout.mask_slot == item.slot or false
        if item.slot and item.name ~= "empty" and item.unlocked then
            table.insert(item.buttons, item.equipped and "custom_unselect" or "m_equip")
        end
    end
end
function CrewManagementGui:populate_skill(params, data, gui)
	local category, henchman_index = unpack(params)

	self:populate_custom(category, henchman_index, tweak_data.upgrades.crew_skill_definitions, crew_skills, data, gui)
end

function CrewManagementGui:populate_ability(henchman_index, data, gui)
	self:populate_custom("ability", henchman_index, tweak_data.upgrades.crew_ability_definitions, crew_abilities, data, gui)
end

function CrewManagementGui:populate_custom(category, henchman_index, definitions, list, data, gui)
    definitions = definitions or {}
    list = list or {}
    local loadout = managers.blackmarket:henchman_loadout(henchman_index)
    local assigned = self:_create_member_loadout_map(category)
    for i, name in ipairs(list) do
        local definition = definitions[name]
        if definition then
            local texture, texture_rect = tweak_data.hud_icons:get_icon_data(definition.icon)
            local equipped = loadout[category] == name
            data[i] = {
                name = name,
                name_id = definition.name_id,
                name_localized = _hu37_gui_localized(definition.name_id, name),
                bitmap_texture = texture,
                hu37_texture_rect = texture_rect,
                category = category,
                unlocked = _hu37_crew_blackmarket_boolean("is_crew_item_unlocked", name),
                equipped = equipped,
                equipped_by = assigned[name] ~= henchman_index and assigned[name] or nil,
                buttons = {equipped and "custom_unselect" or "custom_select"}
            }
            HenchmenU37.crew_grid_item_icon(data[i], texture, texture_rect)
        end
    end
    local capacity = data.override_slots and data.override_slots[1] * data.override_slots[2] or #list
    for i = #list + 1, capacity do
        if not data[i] then
            data[i] = {name = "empty", name_localized = "", category = category, unlocked = true, equipped = false, buttons = {}}
        end
    end
end
function CrewManagementGui:populate_characters(henchman_index, data, gui)
	gui = gui or (managers.menu_component and managers.menu_component._blackmarket_gui)
	if gui and type(gui.populate_characters) == "function" then
		gui:populate_characters(data)
	end

	local preferred = managers.blackmarket:preferred_henchmen() or {}

	for k, v in ipairs(data) do
		local equipped_by = table.get_key(preferred, v.name)

		v.equipped = equipped_by
		v.equipped_by = equipped_by
		v.equipped_text = v.equipped_by and tostring(equipped_by) or nil

		if v.unlocked then
			v.buttons = {
				v.equipped and "custom_unselect" or "custom_select",
				"c_clear_slots"
			}
		else
			v.buttons = {}
		end
	end
end

function CrewManagementGui:populate_suits(henchman_index, data, gui)
    return self:populate_armor_variants(henchman_index, data, gui)
end
function CrewManagementGui:populate_gloves(henchman_index, data, gui)
    -- Gloves/player-style customization is not implemented in Update 37.1.
    return false
end
function CrewManagementGui:populate_suit_variations(henchman_index, data, gui)
    return self:populate_armor_variants(henchman_index, data, gui)
end
function CrewManagementGui:select_weapon(index, data, gui)
    if not data or not data.slot or data.unlocked == false then return false end
    local slot
    if not data.equipped and not data.hu37_default_weapon then slot = data.slot end
    local ok = managers.blackmarket:set_henchman_weapon(index, data.category or "primaries", slot)
    if not ok then return false end
    if gui and type(gui.reload) == "function" then gui:reload() else self:reload() end
    return true
end

function CrewManagementGui:buy_new_weapon(data, gui)
    -- Henchmen can equip only already-crafted player weapons on Update 37.1.
    return false
end
function CrewManagementGui:select_mask(index, data, gui)
	print("[CrewManagementGui]:select_mask", index, data, gui)

	local loadout = managers.blackmarket:henchman_loadout(index)

	loadout.mask = data.name
	loadout.mask_slot = data.slot

	gui:reload()
end

function CrewManagementGui:select_ability(index, data, gui)
	self:select_skill({
		"ability",
		index
	}, data, gui)
end

function CrewManagementGui:select_skill(params, data, gui)
	local loadout_name, henchman_index = unpack(params)
	local map = self:_create_member_loadout_map(loadout_name)
	local loadout = managers.blackmarket:henchman_loadout(henchman_index)

	loadout[loadout_name] = data.name

	if map[data.name] then
		managers.blackmarket:henchman_loadout(map[data.name])[loadout_name] = nil
	end

	gui:reload()
end

function CrewManagementGui:select_characters(data, gui)
	local preferred = managers.blackmarket:preferred_henchmen()

	if data.equipped_by then
		print("unselect")
		managers.blackmarket:set_preferred_henchmen(data.equipped_by, nil)
	else
		local index = math.min(#preferred + 1, 3)

		print(index, #preferred)
		managers.blackmarket:set_preferred_henchmen(index, data.name)
	end

	gui:reload()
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
function CrewManagementGui:clear_character_order(data, gui)
	local preferred = managers.blackmarket:preferred_henchmen()

	for k, v in pairs(preferred) do
		preferred[k] = nil
	end

	gui:reload()
end

-- Update 37.1 armor-sequence picker. Kept in the ported class itself so this
-- path remains safe even when another hook changes compatibility-file order.
function CrewManagementGui:populate_armor_variants(henchman_index, data, gui)
    local armors = tweak_data.blackmarket and tweak_data.blackmarket.armors or {}
    local current = managers.blackmarket:henchman_loadout(henchman_index).armor_variant or "level_1"
    local ids = _hu37_get_armor_ids()
    for i, armor_id in ipairs(ids) do
        local armor = armors[armor_id]
        local unlocked = _hu37_crew_blackmarket_boolean("henchman_armor_unlocked", armor_id)
        local equipped = unlocked and armor_id == current
        local level = HenchmenU37.crew_armor_required_level and HenchmenU37.crew_armor_required_level(armor_id) or 0
        data[i] = {
            name = armor_id,
            name_localized = _hu37_gui_localized(armor and armor.name_id, armor_id),
            category = "armor_variants",
            slot = i,
            unlocked = unlocked,
            equipped = equipped,
            level = level,
            skill_based = armor_id == "level_7",
            skill_name = armor_id == "level_7" and "bm_menu_skill_locked_level_7" or nil,
            lock_texture = not unlocked and (armor_id == "level_7" and "guis/textures/pd2/lock_skill" or "guis/textures/pd2/lock_level") or nil,
            bitmap_texture = "guis/textures/pd2/blackmarket/icons/armors/" .. tostring(armor_id),
            hu37_armor_icon = armor_id,
            hu37_icon_fallback = _hu37_gui_localized(armor and armor.name_id, armor_id),
            buttons = unlocked and {equipped and "custom_unselect" or "custom_select"} or {}
        }
        HenchmenU37.crew_grid_item_icon(data[i], data[i].bitmap_texture)
    end
    local capacity = data.override_slots and data.override_slots[1] * data.override_slots[2] or #ids
    for i = #ids + 1, capacity do
        data[i] = data[i] or {name = "empty", name_localized = "", category = "armor_variants", unlocked = true, equipped = false, buttons = {}}
    end
end

function CrewManagementGui:select_armor_variant(index, data, gui)
    if not data or type(data.name) ~= "string" or data.name == "empty" or data.unlocked == false
        or not _hu37_crew_blackmarket_boolean("henchman_armor_unlocked", data.name) then return false end
    local blackmarket = managers.blackmarket
    if not blackmarket or type(blackmarket.set_henchman_armor_variant) ~= "function" then
        Application:error("[HenchmenU37] set_henchman_armor_variant is unavailable")
        return false
    end
    local ok, reason = blackmarket:set_henchman_armor_variant(index, data.name)
    if not ok then
        Application:error("[HenchmenU37] Could not set armor variant", index, data.name, reason)
        return false
    end
    if managers.menu_scene and type(managers.menu_scene.set_henchmen_loadout) == "function" then
        pcall(managers.menu_scene.set_henchmen_loadout, managers.menu_scene, index)
    elseif managers.menu_scene and type(managers.menu_scene.set_henchmen_profile_preview) == "function" then
        pcall(managers.menu_scene.set_henchmen_profile_preview, managers.menu_scene, index)
    end
    if gui and type(gui.reload) == "function" then
        pcall(gui.reload, gui)
    else
        self:reload()
    end
    return true
end

