-- Run from the mod root: lua tests/crew_main_menu.lua
local n=0
local function eq(a,b) assert(a==b,tostring(a).." ~= "..tostring(b)) end
local function test(name,f) f();n=n+1;print("PASS "..name) end
ModPath=""
HenchmenU37={_crew_management_gui_ported=true}
MenuCallbackHandler={}
local item_class={}
function item_class:new(data)
 return {parameters=function()return data end, name=function()return data.name end}
end
CoreMenuItem={Item=item_class}
local Node={};Node.__index=Node
function Node:new(p)
 -- Match native U37 node parser's menu_components and callback strings.
 if p.menu_components then p.menu_components={p.menu_components} end
 return setmetatable({_items={},_parameters=p},self)
end
function Node:parameters()return self._parameters end
function Node:items()return self._items end
function Node:item(name)for _,i in ipairs(self._items)do if i:name()==name then return i end end end
function Node:insert_item(item,i)table.insert(self._items,i,item)end
function Node:add_item(item)
 local last=self._items[#self._items]
 if last and (last:parameters().last_item or last:parameters().back) then table.insert(self._items,#self._items,item) else table.insert(self._items,item)end
end
function Node:clean_items()self._items={}end
function Node:set_callback_handler(h)self.callback_handler=h end
function Node:trigger_back()
 local callback=self._parameters.back_callback
 if callback then return self.callback_handler[callback](self.callback_handler,self) end
end
CoreMenuNode={MenuNode=Node}
local main=Node:new({name="main"})
local menu={callback_handler=MenuCallbackHandler,data={_nodes={},get_node=function()return main end}}
MenuManager={init=function()end,get_menu=function(_,name)eq(name,"menu_main");return menu end}
Hooks={PostHook=function(_,cls,method,_,fn)local before=cls[method];cls[method]=function(self,...)before(self,...);fn(self,...)end end}
Idstring=function(s)return {key=function()return s end}end
SystemInfo={language=function()return Idstring("english")end}
local closed=0
managers={localization={load_localization_file=function()end,exists=function()return true end,text=function(_,id)return id end},
 menu={get_menu=function(_,name)eq(name,"menu_main");return menu end,open_node=function(_,node)menu.visible_node=menu.data._nodes[node] end},
 menu_component={close_crew_management_gui=function()closed=closed+1 end}}
local function items(skills)
 main:clean_items()
 for _,data in ipairs({{name="crimenet"},skills or {name="random"}, {name="options"},{name="quit",last_item=true}})do main:add_item(item_class:new(data)) end
end
assert(loadfile("hooks/menumanager.lua"))()
test("main menu init inserts localized Crew Management directly after Skills",function()
 for _,skill in ipairs({{name="skilltree"},{name="other",text_id="menu_skills"},{name="skills_new",next_node="skill_tree"}})do
  items(skill);MenuManager:init(true)
  eq(main:items()[3]:name(),"henchmen_u37_entry")
  eq(main:items()[3]:parameters().text_id,"menu_crew_management")
  eq(main:items()[4]:name(),"options")
  MenuManager:init(true);eq(#main:items(),5)
 end
end)
test("main menu without recognizable skills retains an accessible entry before Quit",function()
 items();MenuManager:init(true)
 eq(main:items()[4]:name(),"henchmen_u37_entry");eq(main:items()[5]:name(),"quit")
end)
test("actual main entry callback opens a hidden root without any fallback actions",function()
 MenuCallbackHandler:henchmen_u37_open()
 local root=assert(menu.visible_node)
 eq(root:parameters().gui_class,"MenuNodeHiddenGui")
 eq(root:parameters().no_item_parent,true);eq(root:parameters().hide_bg,true)
 eq(root:parameters().menu_components[1],"crew_management")
 eq(root:parameters().topic_id,"menu_crew_management")
 eq(#root:items(),1);eq(root:items()[1]:name(),"hu37_native_placeholder")
 eq(root:items()[1]:parameters().callback,nil)
 eq(root:items()[1]:parameters().back,nil)
 eq(root:items()[1]:parameters().enabled,false)
 -- Visiting/returning an equipment sub-node does not invoke root trigger_back.
 -- Only a real root back calls this callback, which never blocks navigation.
 eq(closed,0)
 eq(root:trigger_back(),false);eq(closed,1)
 eq(main:items()[4]:name(),"henchmen_u37_entry")
end)
print(n.." main-menu/crew-root regressions passed")
