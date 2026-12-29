-- Run from mod root: lua tests/crew_navigation.lua
local function eq(a,b) assert(a==b,tostring(a).." ~= "..tostring(b)) end
local n=0
local function test(name,f) f();n=n+1;print("PASS "..name) end
function class(base) local c={};c.__index=c;return setmetatable(c,{__index=base}) end
function alive(o)return o~=nil and not o.removed end
function Idstring(s)return {key=function()return s end} end
local unpack_args=table.unpack or unpack
function callback(obj,_,method,...) local args={...};return function(...) local all={};for _,v in ipairs(args) do all[#all+1]=v end;for _,v in ipairs({...})do all[#all+1]=v end;return obj[method](obj,unpack_args(all))end end
ModPath=""
HenchmenU37={}
WalletGuiObject={close_wallet=function(panel)assert(alive(panel),"wallet after panel removal")end}
MenuCallbackHandler={}
MenuManager={init=function()end}
BlackMarketManager={}
BlackMarketGui={}
MenuSceneManager={}
tweak_data={menu={}}
Application={error=function(_,...)error(table.concat({...}," "))end}
Hooks={}
function Hooks:PostHook(class,method,_,fn)
 local before=class[method];class[method]=function(self,...)if before then before(self,...)end;fn(self,...)end
end
local enter,leave,hide,show,preview,back,inventory_native=0,0,0,0,0,0,0
local scene={
 enter_henchmen_preview=function(self)enter=enter+1;self._hu37_preview_active=true;self._current_scene_template="crew_management" end,
 leave_henchmen_preview=function(self)leave=leave+1;self._hu37_preview_active=false end,
 set_henchmen_visible=function(self,b)if b then show=show+1 else hide=hide+1 end end,
 set_henchmen_profile_preview=function(self,index)preview=preview+1;self.last=index end,
 set_scene_template=function(self,name)self._current_scene_template=name end
}
local loc_calls={}
local loc={load_localization_file=function(_,file)table.insert(loc_calls,file)end}
SystemInfo={language=function()return Idstring("russian")end}
managers={menu_scene=scene,blackmarket={},localization=loc,menu={
 back=function(_,queue)eq(queue,true);back=back+1 end,
 open_node=function(_,name,args)eq(name,"blackmarket_node");eq(args[1]._hu37_crew_inventory,true)end
}}
assert(loadfile("hooks/menumanager.lua"))()
assert(loadfile("hooks/crewmanagementgui.lua"))()
local function make_gui(node)
 local parent={remove=function(_,panel)panel.removed=true end}
 local panel={visible=function()return true end,parent=function()return parent end}
 return setmetatable({_panel=panel,_node=node},{__index=CrewManagementGui})
end
CrewManagementGui.new=function(_,ws,fullscreen,node)return make_gui(node)end
HenchmenU37.ensure_crew_icons=function()end
HenchmenU37.ensure_crew_blackmarket_api=function()return true end
HenchmenU37.ensure_crew_scene_api=function()return true end
HenchmenU37.crew_blackmarket_boolean=function()return true end
local native_dofile=dofile
dofile=function(path)if path=="hooks/crewmanagementgui_compat.lua" then return end;return native_dofile(path)end
MenuComponentManager={}
function MenuComponentManager:init()self._active_components={}end
function MenuComponentManager:update()end
function MenuComponentManager:close()self.native_closed=true end
function MenuComponentManager:input_focus()return self._native_focus end
function MenuComponentManager:back_pressed()inventory_native=inventory_native+1;return false end
function MenuComponentManager:set_active_components(components,node)
 local remaining={};for name in pairs(self._active_components)do remaining[name]=true end
 for _,name in ipairs(components)do local component=self._active_components[name];if component then component.create(node);remaining[name]=nil end end
 for name in pairs(remaining)do self._active_components[name]:close()end
end
assert(loadfile("hooks/menucomponentmanager.lua"))()
local c=setmetatable({},{__index=MenuComponentManager});c:init();managers.menu_component=c
local function node(name)local p={name=name};return {parameters=function()return p end}end
local root=node("henchmen_u37")
local inventory=node("blackmarket_node")
test("language catalogs explicitly loaded once EN then RU",function()
 eq(HenchmenU37.ensure_localization(),true);eq(HenchmenU37.ensure_localization(),true)
 eq(#loc_calls,2);eq(loc_calls[1],"loc/english.txt");eq(loc_calls[2],"loc/russian.txt")
end)
test("numeric focus and ESC dispatch preserve hard modal focus",function()
 c:set_active_components({"crew_management"},root);eq(enter,1)
 eq(c:input_focus(),1);c._native_focus=true;eq(c:input_focus(),true);c._native_focus=nil
 eq(c:back_pressed(),true);eq(back,1);c:back_pressed();eq(back,1)
 c:set_active_components({},node("main"));eq(leave,1);eq(c._crew_management_gui,nil)
end)
test("skill/ability refresh rebuilds only cards, not the scene",function()
 c:set_active_components({"crew_management"},root);local entered=enter;local left=leave
 local old=c._crew_management_gui;old:_hu37_refresh_after_selection(2,old,false)
 eq(preview,0);c:update();assert(c._crew_management_gui~=old)
 eq(enter,entered);eq(leave,left);eq(preview,0)
 c._crew_management_gui:_hu37_refresh_after_selection(2,nil,true);eq(preview,1);eq(scene.last,2)
 c:update();eq(enter,entered);eq(leave,left);eq(preview,1)
end)
test("native inventory return retains crew scene and ESC is native there",function()
 local entered,left=enter,leave
 c._crew_management_gui:_hu37_open_inventory({})
 c:set_active_components({},inventory)
 eq(hide,1);eq(leave,left);eq(c._crew_management_gui,nil)
 c:back_pressed();eq(inventory_native,1)
 c:set_active_components({},inventory);eq(hide,1)
 scene._current_scene_template="item"
 c:set_active_components({"crew_management"},root)
 eq(enter,entered);eq(leave,left);eq(show,1);eq(scene._current_scene_template,"crew_management")
 c:set_active_components({},node("main"));eq(leave,left+1)
 c:set_active_components({},inventory);eq(scene._hu37_preview_active,false)
end)
test("menu manager shutdown exits previews even from crew inventory",function()
 c:set_active_components({"crew_management"},root)
 c._crew_management_gui:_hu37_open_inventory({})
 c:set_active_components({},inventory)
 local left=leave
 c:close();eq(leave,left+1);eq(c.native_closed,true)
end)
print(n.." crew navigation regressions passed")
