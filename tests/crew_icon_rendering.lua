-- Run from the mod root: lua tests/crew_icon_rendering.lua
local function read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a")
    f:close()
    return s
end
local function between(source, first, last)
    local a = assert(source:find(first, 1, true), first)
    local b = assert(source:find(last, a + #first, true), last)
    return source:sub(a, b - 1)
end
local gui = read("hooks/crewmanagementgui.lua")
local compat = read("hooks/crewmanagementgui_compat.lua")
assert((loadstring or load)(gui), "GUI must parse")
assert((loadstring or load)(compat), "compat must parse")
CrewManagementGui = {}
HenchmenU37 = {}
medium_font = "font"
medium_font_size = 20
math.round = math.round or function(v) return math.floor(v + 0.5) end
local found = {}
DB = {has = function(self, ext, path) assert(ext == "texture"); return found[path] == true end}
Idstring = function(s) return s end
alive = function(o) return o ~= nil and not o.removed end
local loadout = {}
managers = {blackmarket = {henchman_loadout = function() return loadout end},
    localization = {to_upper_text = function(self, id) return id == "menu_loadout_empty" and "EMPTY" or id end,
        text = function(self, id) return id end}}
tweak_data = {
    upgrades = {crew_ability_definitions = {crew_inspire={icon="ability",name_id="Inspire"}},
        crew_skill_definitions = {crew_healthy={icon="skill",name_id="Healthy"}}},
    hud_icons = {get_icon_data = function(self, id) return id, {128, 0, 128, 128} end},
    screen_colors = {button_stage_2 = "selected", button_stage_3 = "not selected"},
    menu = {pd2_medium_font = "font", pd2_medium_font_size = 20}
}
callback = function(self, instance, name, index) return function() end end
_hu37_gui_localized = function(id, fallback) return id or fallback end
local dimension = 512
local function widget(parent, cfg, kind)
    local o = {cfg=cfg,parent_object=parent,kind=kind,width=100,height=50,fs=20}
    function o:parent() return self.parent_object end
    function o:size() return self.width,self.height end
    function o:w() return self.width end
    function o:h() return self.height end
    function o:x() return 0 end
    function o:y() return 0 end
    function o:bottom() return self.height end
    function o:center() return 0,0 end
    function o:set_center() end
    function o:set_center_x() end
    function o:set_y() end
    function o:set_size(w,h) self.width=w;self.height=h end
    function o:set_h(h) self.height=h end
    function o:font_size() return self.fs end
    function o:set_font_size(s) self.fs=s end
    function o:text_rect() return 0,0,60,20 end
    function o:set_position() end
    function o:texture_width() return dimension end
    function o:texture_height() return dimension end
    function o:panel(config) return widget(self,config,"panel") end
    function o:bitmap(config) assert(config.hu37_fallback_text==nil); return widget(self,config,"bitmap") end
    function o:text(config) local t=widget(self,config,"text"); self.text_child=t; return t end
    function o:child(n) return self.text_child end
    function o:remove(child) child.removed=true end
    function o:move() end
    function o:grow() end
    function o:set_texture_rect(...) self.crop={...} end
    return o
end
local function run(s)
    assert((loadstring or load)(s))()
end
run(between(gui,"local function make_fine_text(","local function select_anim(") ..
    between(gui,"-- Check the actual Diesel database","function CrewManagementGui:_add_bitmap_panel_row(") ..
    between(gui,"function CrewManagementGui:create_ability_button(","function CrewManagementGui:create_suit_button("))
local parent={_item_w=100,_item_h=80,_image_max_h=64}
setmetatable(parent,{__index=CrewManagementGui})
CrewManagementGuiLoadoutItem={new=function(self, owner, panel, config, name)
    local p,item,bitmap=owner:_add_bitmap_panel(panel,config)
    return item,bitmap
end}
local panel=widget(nil,{},"panel")

-- Empty loadout rows use the original plus asset, or readable text.
HenchmenU37.crew_empty_icon = "empty_asset"
found.empty_asset = true
local a, bitmap = parent:create_ability_button(panel,1)
assert(bitmap and a.cfg.texture=="empty_asset")
local s,b = parent:create_skill_button(panel,1)
assert(b and s.cfg.texture=="empty_asset")
HenchmenU37.crew_empty_icon = nil
a,bitmap=parent:create_ability_button(panel,1)
assert(not bitmap and a.cfg.text=="EMPTY")
s,b=parent:create_skill_button(panel,1)
assert(not b and s.cfg.text=="EMPTY")

-- Actual selected ability/skill rows preserve the atlas rectangle.
loadout.ability="crew_inspire";loadout.skill="crew_healthy"
found.ability=true;found.skill=true
a,bitmap=parent:create_ability_button(panel,1)
assert(bitmap and a.cfg.texture_rect[1]==128)
s,b=parent:create_skill_button(panel,1)
assert(b and s.cfg.texture_rect[1]==128)
-- DB entry without a renderable texture must become text, not NaN size.
dimension=0
a,bitmap=parent:create_ability_button(panel,1)
assert(not bitmap and a.cfg.text=="Inspire")
s,b=parent:create_skill_button(panel,1)
assert(not b and s.cfg.text=="Healthy")
dimension=512
found.ability=nil
a,bitmap=parent:create_ability_button(panel,1)
assert(not bitmap and a.cfg.text=="Inspire")

-- Inventory data and native callback crop; unavailable icon uses mid-text.
local grid={name_localized="Inspire"}
HenchmenU37.crew_grid_item_icon(grid,"ability",{128,0,128,128})
assert(not grid.bitmap_texture and grid.mid_text.selected_text=="Inspire")
grid={name_localized="Healthy"}
HenchmenU37.crew_grid_item_icon(grid,"skill",{128,0,128,128})
assert(grid.bitmap_texture=="skill")
BlackMarketGuiSlotItem={texture_loaded_clbk=function(self,id)
    self._bitmap=widget(self._panel,{texture=id},"bitmap")
end}
_hu37_has_method=function(c,n) return type(c[n])=="function" end
unpack = unpack or table.unpack
run(between(compat,"if BlackMarketGuiSlotItem and _hu37_has_method(BlackMarketGuiSlotItem, \"texture_loaded_clbk\")","-- U37 sizes text fields"))
local slot={_panel=panel,_data=grid}
BlackMarketGuiSlotItem.texture_loaded_clbk(slot,"skill")
assert(slot._bitmap.crop[1]==128 and slot._bitmap.crop[3]==128)
dimension=0
panel.text_child=nil
BlackMarketGuiSlotItem.texture_loaded_clbk(slot,"skill")
assert(not slot._bitmap and slot._text_in_mid)
assert(slot._data.mid_text.selected_text=="Healthy" and panel.text_child.cfg.text=="Healthy")
print("crew_icon_rendering: empty and selected row icons, zero-size fallback, inventory crop and text fallback passed")
