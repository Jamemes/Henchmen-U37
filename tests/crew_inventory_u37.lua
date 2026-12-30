-- Run from the mod root. Model BLT's shared global path and U37's tab lifecycle.
unpack = unpack or table.unpack
local post = {}
Hooks = {PostHook = function(_, _, _, id, fn) post[id] = fn end}
class = function() return {} end
Idstring = function(s) return s end
callback = function(obj, _, method, param)
    local f = assert(obj[method], method)
    if param ~= nil then return function(...) return f(obj, param, ...) end end
    return function(...) return f(obj, ...) end
end
Application = {error = function(_, msg, detail) error(msg .. " " .. tostring(detail)) end}
WalletGuiObject, MenuCallbackHandler = {}, {}
MenuComponentManager = {mouse_pressed = function() error("wheel escaped the crew menu") end}
tweak_data = {menu = {}, gui = {}, upgrades = {}, screen_colors = {button_stage_3="normal",button_stage_2="selected"}, blackmarket = {characters = {russian = {}}, armors = {
    level_1 = {sequence = "var_model_01", name_id = "light"}
}}, weapon = {amcar = {category = "assault_rifle"}, pistol = {category = "pistol"},
    rifle = {categories = {"snp"}}}, hud_icons = {get_icon_data = function(_, key)
        assert(not key:match("^ability_") and not key:match("^skill_"))
        return "atlas", {0,0,32,32}
    end}}
ModPath = "./"
dofile("hooks/menucomponentmanager.lua")
assert(not BlackMarketManager and not HenchmenU37.crew_blackmarket_boolean)
ModPath = "mods/PAYDAY-2-BeardLib/"
BlackMarketManager, MenuSceneManager, UpgradesTweakData = {}, {}, {}
CriminalsManager = {MAX_NR_TEAM_AI = 3, convert_old_to_new_character_workname = function(n) return n end}
dofile("hooks/blackmarketmanager.lua")
dofile("hooks/upgradestweakdata.lua")
post.HenchmenU37_AddCrewSkillDefinitions(tweak_data.upgrades)
local profiles = {{}, {}, {}}
local market = setmetatable({_global = {_selected_henchmen = profiles, weapons = {amcar = {unlocked = true}, pistol = {unlocked = true}, rifle = {unlocked = true}}}}, {__index = BlackMarketManager})
local component = setmetatable({post_event = function() end}, {__index = MenuComponentManager})
local opened
managers = {blackmarket = market, menu_component = component, localization = {
    text = function(_, id) return id end, exists = function() return true end
}, menu = {open_node = function(_, name, args)
    assert(name == "blackmarket_node")
    opened = args[1]
end}}
BlackMarketGuiButtonItem = {new = function(_, panel, data) return {_data = data} end}
BlackMarketGui = {
    identifiers = {weapon = "weapon", mask = "mask"},
    populate_characters = function(self, tab)
        assert(self.constructing)
        tab[1] = {name = "russian", unlocked = true, "c_equip"}
    end,
    populate_weapon_category = function(self, cat, tab)
        assert(self.constructing and cat == "primaries")
        for i, id in ipairs({"amcar","pistol","rifle"}) do
            tab[i] = {name = id, slot = i, category = cat, unlocked = true, "w_sell"}
        end
    end,
    populate_masks = function(self, tab)
        assert(self.constructing)
        tab[1] = {name = "test_mask", slot = 2, unlocked = true, "m_sell"}
        tab[2] = {name = "empty", slot = 3, empty_slot = true, unlocked = true, "m_buy"}
    end,
    set_info_text = function(_, id, text) return text end,
    update_info_text = function(self)
        local item=self._slot_data
        self.info_lock_bitmap = item.lock_texture and item.lock_texture ~= true
        self.info_warning = self:set_info_text(3, self.info_lock_bitmap and "     " or "")
    end,
    show_btns = function(self, slot) self.action = slot._data[1] end,
    reload = function(self) self.reloaded = true end
}
function CrewManagementGui:new(_, _, node)
    return setmetatable({_node = node, close = function() end}, {__index = self})
end
local node = {}
component:create_crew_management_gui(node)
local crew = assert(component._crew_management_gui)
local wrapper = BlackMarketGui.show_btns
local ability = setmetatable({inside = function() return true end,
    _func_down = callback(crew, crew, "next_ability", 1)}, {__index = CrewManagementGuiLoadoutItem})
crew._selected_btn = ability
component:mouse_pressed(nil, "mouse wheel down", 1, 1)
assert(profiles[1].ability == "crew_interact" and crew._hu37_refresh)
crew:next_ability(1)
assert(profiles[1].ability == "crew_inspire")
ModPath = "mods/BeyondCheat/"
post.HenchmenU37_RefreshCrew(component)
assert(component._crew_management_gui ~= crew and BlackMarketGui.show_btns == wrapper)
crew = component._crew_management_gui
local function build_tab()
    local tab = opened[1]
    local gui = setmetatable({_data = opened, constructing = true, _buttons = {},
        _btns = {w_equip = {_data = {}}, m_equip = {_data = {}}}}, {__index = BlackMarketGui})
    assert(component._blackmarket_gui == nil)
    tab.on_create_func = callback(gui, gui, tab.on_create_func_name)
    tab.on_create_func(tab)
    gui.constructing = false
    return tab, gui
end
local function select_item(gui, item)
    gui:show_btns({_data = item})
    assert(gui.action and not item[1])
    gui._btns[gui.action]._data.callback(item, {})
    assert(gui.reloaded)
end
crew:open_character_menu(1)
local tab, gui = build_tab()
assert(tab[1].name == "russian" and not tab[1][1])
select_item(gui, tab[1])
assert(market:preferred_henchmen(1) == "russian")
tab, gui = build_tab()
assert(tab[1].equipped_by == 1)
select_item(gui, tab[1])
assert(not market:preferred_henchmen(1))
crew:open_ability_menu(2)
tab, gui = build_tab()
assert(#tab == 16 and tab[6].name == "crew_ai_counter_strike")
assert(tab[7].name == "crew_ai_counter_tase" and tab[8].name == "empty")
gui._tabs, gui._selected, gui._slot_data = {{_data = tab}}, 1, tab[2]
assert(gui:set_info_text(1, "") == "hu37_ability_inspire")
assert(gui:set_info_text(4, ""):find("hu37_ability_inspire_desc", 1, true))
assert(BlackMarketGui.set_info_text({}, 1, "native") == "native")
select_item(gui, tab[2])
assert(profiles[2].ability == "crew_inspire" and not profiles[1].ability and not profiles[1].ability_name)
crew:open_skill_menu({"skill",3})
tab, gui = build_tab()
assert(tab[8].name == "crew_eager")
select_item(gui, tab[8])
assert(profiles[3].skill == "crew_eager")
crew:open_suit_menu(2)
tab = build_tab()
assert(tab[1].name == "level_1")
crew:open_weapon_category_menu("primaries", 1)
tab, gui = build_tab()
assert(tab[1].hu37_default_weapon and tab[1].equipped and tab[2].buttons[1] == "w_equip" and not tab[2][1] and not tab[3].unlocked and tab[4].unlocked)
gui._tabs,gui._selected,gui._slot_data={{_data=tab}},1,tab[3]
local lock=tab[3].lock_texture
gui:update_info_text()
assert(not gui.info_lock_bitmap and gui.info_warning==tab[3].lock_text.."\n")
assert(tab[3].lock_texture==lock)
local normal={lock_texture="native",lock_text="native warning"}
local ordinary=setmetatable({_tabs={{_data={}}},_selected=1,_slot_data=normal},{__index=BlackMarketGui})
ordinary:update_info_text()
assert(ordinary.info_lock_bitmap and ordinary.info_warning=="     " and normal.lock_texture=="native")

local crafted = {
    primaries = {{factory_id = "rifle", weapon_id = "amcar", blueprint = {"barrel"}, texture_switches = {barrel = "red"}}},
    masks = {[2] = {mask_id = "test_mask", blueprint = {pattern = {id = "stripes"}}}}
}
function deep_clone(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, item in pairs(value) do result[key] = deep_clone(item) end
    return result
end
function market:get_crafted_category_slot(cat, slot) return crafted[cat][slot] end
function market:get_weapon_name_by_category_slot() return "AMCAR" end
function market:get_mask_name_by_category_slot() return "Test mask" end
function market:is_mask_slot_unlocked() return true end
tweak_data.blackmarket.masks = {test_mask = {unit = "mask"}}
tweak_data.weapon.factory = {rifle_npc = {uses_parts = {"barrel"}}}
managers.weapon_factory = {
    blueprint_to_string = function(_, factory, bp)
        assert(factory == "rifle_npc" and bp[1] == "barrel")
        return "1 "
    end,
    unpack_blueprint_from_string = function() return {"barrel"} end
}
select_item(gui, tab[2])
assert(profiles[1].primary_slot == 1 and profiles[1].primary_blueprint_string == "1 ")
assert(profiles[1].primary_weapon_id == "amcar")
profiles[1].primary_texture_switches.barrel = "blue"
assert(crafted.primaries[1].texture_switches.barrel == "red")
crew:open_mask_category_menu(2)
tab, gui = build_tab()
assert(tab[1].hu37_default_mask and tab[1].equipped and tab[2].buttons[1] == "m_equip" and not tab[2][1] and #tab[3].buttons == 0)
select_item(gui, tab[2])
assert(profiles[2].mask_slot == 2 and profiles[2].mask_blueprint.pattern.id == "stripes")
profiles[2].mask_blueprint.pattern.id = "dots"
assert(crafted.masks[2].blueprint.pattern.id == "stripes")
tab, gui = build_tab()
assert(tab[1].hu37_default_mask and not tab[1].equipped and tab[1].buttons[1] == "m_equip")
select_item(gui, tab[1])
assert(profiles[2].mask == "character_locked" and profiles[2].mask_slot == nil and profiles[2].mask_blueprint == nil)
crew:open_weapon_category_menu("primaries", 1)
tab, gui = build_tab()
assert(tab[1].hu37_default_weapon and not tab[1].equipped)
select_item(gui, tab[1])
assert(profiles[1].primary == nil and profiles[1].primary_slot == nil)
crew:reload()
component:close_crew_management_gui()
post.HenchmenU37_RefreshCrew(component)
assert(not component._crew_management_gui)
print("U37 delayed hook, wheel and six crew inventory tabs: PASS")
