-- Native GUI geometry path regression: reproduce a texture that is present,
-- dimensions valid, but rendered transparent. The crew grids must never
-- request that texture and must show the original alpha-mask rectangles.
local function read(path)
    local f=assert(io.open(path,"rb"));local s=f:read("*a");f:close();return s
end
local function excerpt(s,a,b)
    local i=assert(s:find(a,1,true));local j=assert(s:find(b,i+#a,true));return s:sub(i,j-1)
end
local function run(s) assert((loadstring or load)(s))() end
HenchmenU37={}
Color={white={}}
-- Actual startup helper loads the art file as a side effect. Make the DDS
-- loader fail the test if it ever attempts the previously invisible atlases.
Idstring=function(s)return s end
local registered={}
DB={has=function(self,ext,id)
    assert(not id:find("ai_abilities") and not id:find("ai_skills") and not id:find("add_icon"))
    return registered[id] == true
end,create_entry=function(self,ext,id,file)
    assert(id:find("mouse_buttons") or id:find("crewmanagement_icon"))
    registered[id]=true
end}
TextureCache={retrieve=function(self,id) assert(registered[id]) end}
tweak_data={hud_icons={},upgrades={crew_skill_definitions={},crew_ability_definitions={}}}
local original_dofile=dofile
-- early-pd2-superblt InitiateState.cpp luaF_dofile: lua_pcall requests
-- zero results and the C wrapper returns zero. Reproduce it exactly.
dofile=function(path)
    original_dofile(path)
    return
end
local logs={}
log=function(s) logs[#logs+1]=s end
dofile("hooks/crew_icons.lua")
assert(HenchmenU37.ensure_crew_icons(""))
assert(#logs==1 and logs[1]:find("initialized",1,true))
assert(type(HenchmenU37._crew_icon_masks)=="table")
assert(type(HenchmenU37._install_crew_art)=="function")
assert(HenchmenU37.ensure_crew_icons("") and #logs==1, "do not reload on each menu")
dofile=original_dofile
assert(HenchmenU37.has_crew_art("crew_healthy"))
assert(HenchmenU37.crew_empty_icon==nil)

local ids={"crew_healthy","crew_sturdy","crew_evasive","crew_motivated","crew_regen","crew_quiet","crew_generous","crew_eager",
    "crew_inspire","crew_scavenge","crew_interact","crew_ai_ap_ammo","crew_ai_cable_ties","crew_ai_flashbang","crew_ai_counter_strike","crew_ai_counter_tase","empty"}
local calls=0
local function panel(w,h,cfg)
    local p={cfg=cfg or {},children={},rects={},width=w,height=h}
    function p:w() return self.width end
    function p:h() return self.height end
    function p:set_center(x,y) self.cx=x; self.cy=y end
    function p:center() return self.width/2,self.height/2 end
    function p:set_center_x(x) self.cx=x end
    function p:set_y(y) self.y=y end
    function p:set_h(h) self.height=h end
    function p:bottom() return (self.y or 0)+self.height end
    function p:panel(c) local x=panel(c.w,c.h,c);self.children[#self.children+1]=x;return x end
    function p:rect(c)
        assert(c.alpha>0 and c.alpha<=1 and c.color==Color.white)
        assert(c.x>=0 and c.y>=0 and c.w>0 and c.h>0)
        assert(c.x+c.w<=self.width+0.00001 and c.y+c.h<=self.height+0.00001)
        self.rects[#self.rects+1]=c;calls=calls+1
    end
    function p:bitmap() error("Transparent bitmap path must not be used") end
    function p:remove(c) c.removed=true end
    return p
end
alive=function(p) return p~=nil and not p.removed end
local signatures={}
for _,id in ipairs(ids) do
    assert(HenchmenU37.has_crew_art(id))
    local p=panel(130,90)
    local icon=assert(HenchmenU37.create_crew_art(p,id,64,1))
    assert(icon.cx==65 and icon.cy==45 and #icon.rects>0 and #icon.rects<1800)
    local sig={}
    for _,r in ipairs(icon.rects) do
        sig[#sig+1]=table.concat({r.x,r.y,r.w,r.h,r.alpha},":")
    end
    sig=table.concat(sig,";")
    assert(not signatures[sig], "duplicate crew artwork")
    signatures[sig]=true
end
assert(calls<25000 and not HenchmenU37.has_crew_art("missing"))
local gui=read("hooks/crewmanagementgui.lua")
local compat=read("hooks/crewmanagementgui_compat.lua")
CrewManagementGui={}
DB={has=function() error("Custom crew art must not need DB") end}
Idstring=function(s) return s end
tweak_data={screen_colors={button_stage_3="normal",button_stage_2="selected"}, menu={}}
run(excerpt(gui,"-- Check the actual Diesel database","function CrewManagementGui:_add_bitmap_panel_row("))
local parent=setmetatable({_item_w=100,_item_h=80,_image_max_h=64},{__index=CrewManagementGui})
local p=panel(100,80)
-- Full crew buttons use the same geometry, even when DDS is absent.
local row,icon,kind=parent:_add_bitmap_panel(p,{hu37_crew_icon="empty",hu37_fallback_text="Empty"})
assert(kind=="art" and #icon.rects>0)
row,icon,kind=parent:_add_bitmap_panel(p,{texture="invisible",hu37_crew_icon="crew_inspire",hu37_fallback_text="Inspire"})
assert(kind=="art" and #icon.rects>0)
-- Reproduce the target native tab lifecycle: it invokes on_create_func,
-- then resolves unique_slot_class from _G and calls :new. The native slot
-- class may only become available after the compatibility loader ran.
local native_calls=0
local function native_class()
    local cls={}
    function cls:init(main,data,x,y,w,h)
        native_calls=native_calls+1
        self._panel=panel(w,h)
        self._data=data
        if data.hu37_crew_icon then
            assert(not data.bitmap_texture and not data.hu37_texture_rect)
        end
        -- U37.1 native non-textured mini_icons semantics: rect at padding + left/top.
        for _,r in ipairs(data.mini_icons or {}) do
            assert(not r.texture and not r.text and r.layer==1 and r.blend_mode=="add")
            self._panel:rect({x=5+r.left,y=5+r.top,w=r.w,h=r.h,alpha=r.alpha,color=r.color})
        end
        self.mid_text=data.mid_text
    end
    function cls:new(...)
        local instance=setmetatable({}, {__index=self})
        instance:init(...)
        return instance
    end
    return cls
end
class=function(base)
    local cls={}
    for k,v in pairs(base) do cls[k]=v end
    return cls
end
_hu37_has_method=function(c,n)return type(c)=="table" and type(c[n])=="function"end
BlackMarketGui={}
BlackMarketGuiSlotItem=nil
run(excerpt(compat,"if BlackMarketGui and not BlackMarketGui._hu37_populate_crew_page then","-- Add the custom inventory identifier"))
run(excerpt(compat,"-- Native BlackMarketGuiTabItem:init picks","-- The old stock armor art"))
assert(not HenchmenU37.install_crew_art_slot())
local function build_tab(ids,category)
    local data={_hu37_populate=function(rows)
        for i,id in ipairs(ids) do
            rows[i]={name=id,name_localized=id,category=category,equipped=i==7}
            HenchmenU37.crew_grid_item_icon(rows[i],"invisible",{0,0,128,128})
        end
    end}
    BlackMarketGui:_hu37_populate_crew_page(data)
    return data
end
local function make_slot(data)
    local cls=data.unique_slot_class and _G[data.unique_slot_class] or BlackMarketGuiSlotItem
    return cls:new(p,data,0,0,132,72)
end
BlackMarketGuiSlotItem=native_class()
local original_init=BlackMarketGuiSlotItem.init
local skills=build_tab({(unpack or table.unpack)(ids,1,8)},"skill")
for i,data in ipairs(skills) do
    assert(data.unique_slot_class=="HenchmenCrewArtSlotItem")
    local slot=make_slot(data)
    assert(#slot._panel.rects>0 and not slot.mid_text)
    assert(data.equipped==(i==7))
end
assert(BlackMarketGuiSlotItem.init==original_init)
local initial=HenchmenCrewArtSlotItem
local has_art=HenchmenU37.has_crew_art
HenchmenU37.has_crew_art=nil
local no_helper=build_tab({"crew_healthy"},"skill")
assert(no_helper[1].hu37_crew_icon=="crew_healthy" and no_helper[1].unique_slot_class)
HenchmenU37.has_crew_art=has_art
-- Simulate native class redefinition/reload between menus.
BlackMarketGuiSlotItem=native_class()
local abilities=build_tab({(unpack or table.unpack)(ids,9,16)},"ability")
assert(HenchmenCrewArtSlotItem~=initial)
for _,data in ipairs(abilities) do
    local slot=make_slot(data)
    assert(#slot._panel.rects>0 and not slot.mid_text)
end
-- Absent, stale or throwing art helpers must never produce blank cells.
local original=HenchmenU37.crew_art_mini_icons
for _,mode in ipairs({"absent","empty","throw"}) do
    if mode=="absent" then HenchmenU37.crew_art_mini_icons=nil
    elseif mode=="empty" then HenchmenU37.crew_art_mini_icons=function()return {}end
    else HenchmenU37.crew_art_mini_icons=function()error("renderer failed")end end
    local slot=make_slot(skills[1])
    assert(slot.mid_text and slot.mid_text.noselected_text=="crew_healthy")
    assert(not skills[1].bitmap_texture)
end
HenchmenU37.crew_art_mini_icons=original
local native={name="ordinary_weapon",bitmap_texture="native_weapon"}
local slot=make_slot(native)
assert(native.bitmap_texture=="native_weapon" and #slot._panel.rects==0 and native_calls==20)
print("PASS: original icons, native unique-slot selection after late class definition/reload, all skill and ability cells, visible fallback, ordinary inventory unchanged")
