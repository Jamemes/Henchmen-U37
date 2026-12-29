-- Regression harness for the Update 37.1 armor appearance slot.
local opened_node, scene_refresh, armor_refresh = nil, 0, nil

_G.class = function(base)
    local class_table = {}
    class_table.__index = class_table
    if base then
        setmetatable(class_table, {__index = base})
        class_table.super = base
    end
    return class_table
end
_G.tweak_data = {
    menu = {},
    blackmarket = {
        armors = {
            level_1 = {name_id = "bm_armor_level_1", sequence = "var_model_01"},
            level_2 = {name_id = "bm_armor_level_2", sequence = "var_model_02"}
        }
    }
}
_G.WalletGuiObject = {close_wallet = function() end, set_wallet = function() end}
_G.MenuCallbackHandler = {}
_G.BlackMarketGui = {identifiers = {custom = "custom", weapon = "weapon", mask = "mask"}}
_G.Idstring = function(value) return value end
_G.callback = function(object, _, method_name, fixed_arg)
    return function(...)
        return object[method_name](object, fixed_arg, ...)
    end
end
_G.Application = {error = function() end}
_G.HenchmenU37 = {crew_blackmarket_boolean = function() return true end}
_G.CriminalsManager = {MAX_NR_TEAM_AI = 3}
_G.managers = {
    blackmarket = {
        _loadout = {armor_variant = "level_1"},
        henchman_loadout = function(self) return self._loadout end,
        set_henchman_armor_variant = function(self, index, armor_id)
            self._loadout.armor_variant = armor_id
            armor_refresh = armor_id
            return true
        end,
        preferred_henchmen = function() return "dallas" end
    },
    localization = {
        exists = function() return true end,
        text = function(_, id) return id end,
        to_upper_text = function(_, id) return string.upper(id) end
    },
    menu_scene = {
        remove_item = function() end,
        set_henchmen_player_override = function() end,
        set_henchmen_loadout = function(_, index) scene_refresh = index end
    },
    menu = {open_node = function(_, name, data) opened_node = {name = name, data = data} end}
}

-- Load the actual ported class. The modern method must not be needed at all.
dofile("hooks/crewmanagementgui.lua")
CrewManagementGuiLoadoutItem.new = function(_, owner, panel, texture, title, category, on_select, on_prev, on_next)
    return {owner = owner, panel = panel, texture = texture, title = title, category = category,
        on_select = on_select, on_prev = on_prev, on_next = on_next}
end

local gui = setmetatable({_node = {}}, CrewManagementGui)
local button = gui:create_suit_button({}, 1)
assert(button.title == "bm_armor_level_1", "armor slot did not use the current U37.1 armor label")
assert(button.texture.texture == "guis/textures/pd2/blackmarket/icons/armors/level_1", "armor slot icon path is incorrect")

local data = {override_slots = {3, 3}}
gui:populate_armor_variants(1, data)
assert(data[1].name == "level_1" and data[2].name == "level_2", "armor picker did not enumerate U37.1 armor sequences")
assert(data[1].equipped and not data[2].equipped, "armor picker equipped state is incorrect")

local fake_inventory_gui = {reload = function() end}
assert(gui:select_armor_variant(1, {name = "level_2"}, fake_inventory_gui), "armor selection failed")
assert(managers.blackmarket:henchman_loadout(1).armor_variant == "level_2", "selected armor was not persisted")
assert(scene_refresh == 1 and armor_refresh == "level_2", "selected armor did not refresh the correct preview")

gui:open_suit_menu(1)
assert(opened_node and opened_node.name == "blackmarket_node", "armor picker did not open the native blackmarket node")
assert(opened_node.data[1].category == "armor_variants", "armor picker opened the modern player-style category")

print("crewmanagementgui U37.1 armor API harness: PASS")
