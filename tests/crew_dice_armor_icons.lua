-- Exercise actual crew row and U37 grid code with a coordinate-correct panel
-- mock. A child center is always in its own parent's coordinate space.
local function read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a")
    f:close()
    return s
end
local function between(s, a, b)
    local i = assert(s:find(a, 1, true), a)
    local j = assert(s:find(b, i+#a, 1, true), b)
    return s:sub(i, j-1)
end
local function run(s) assert((loadstring or load)(s))() end
local gui = read("hooks/crewmanagementgui.lua")
local compat = read("hooks/crewmanagementgui_compat.lua")
HenchmenU37 = {}
CrewManagementGui = {}
Color = {white = {}}
math.round = math.round or function(x) return math.floor(x+0.5) end
Idstring = function(x) return x end
DB = {has = function(_, _, p) return p=="armor" or p=="character" end}
alive = function(v) return v ~= nil and not v.removed end
managers = {localization = {text = function(_, k) return k end}}
tweak_data = {menu = {pd2_small_font_size=16}, screen_colors={button_stage_2=2,button_stage_3=3}}
small_font_size=16;medium_font_size=20
local function object(p,c,kind)
    local o={parent_obj=p,x0=c.x or 0,y0=c.y or 0,w0=c.w or 128,h0=c.h or 64,
        texture=c.texture,kind=kind,children={},fs=c.font_size or 16,rects={}}
    function o:parent() return self.parent_obj end
    function o:w() return self.w0 end
    function o:h() return self.h0 end
    function o:x() return self.x0 end
    function o:y() return self.y0 end
    function o:right() return self.x0+self.w0 end
    function o:bottom() return self.y0+self.h0 end
    function o:size() return self.w0,self.h0 end
    function o:set_w(w) self.w0=w end
    function o:set_h(h) self.h0=h end
    function o:set_x(x) self.x0=x end
    function o:set_y(y) self.y0=y end
    function o:set_size(w,h) self.w0,self.h0=w,h end
    function o:set_position(x,y) self.x0,self.y0=x,y end
    function o:center() return self.x0+self.w0/2,self.y0+self.h0/2 end
    function o:set_center(x,y) self.x0=x-self.w0/2;self.y0=y-self.h0/2 end
    function o:set_center_x(x) self.x0=x-self.w0/2 end
    function o:set_center_y(y) self.y0=y-self.h0/2 end
    function o:texture_width() return 256 end
    function o:texture_height() return 256 end
    function o:set_texture_rect(...) self.crop={...} end
    function o:font_size() return self.fs end
    function o:set_font_size(s) self.fs=s end
    function o:text_rect() return 0,0,40,20 end
    function o:remove(c) c.removed=true end
    function o:stop() end
    function o:rect(cfg) table.insert(self.rects,cfg) end
    function o:panel(cfg) local child=object(self,cfg,"panel");table.insert(self.children,child);return child end
    function o:bitmap(cfg)
        assert(cfg.texture ~= "guis/textures/pd2/dice_icon","must not ask U37 for a missing modern dice texture")
        local child=object(self,cfg,"bitmap");table.insert(self.children,child);return child
    end
    function o:text(cfg) return object(self,cfg,"text") end
    return o
end

-- Load exact generated mask and renderer; random icon is not a native path.
dofile("hooks/crew_icon_art.lua")(dofile("hooks/crew_icon_masks.lua"))
assert(not HenchmenU37.has_crew_art("dice"), "dice must not be duplicated in the shared runtime masks")
run(between(gui,"local function make_fine_text(","local function select_anim(") ..
    between(gui,"-- Check the actual Diesel database","function CrewManagementGui:create_mask_button("))
local owner=setmetatable({_item_w=100,_item_h=84,_image_max_h=64},{__index=CrewManagementGui})
local column=object(nil,{w=100,h=0},"panel")
local first, a = owner:_add_bitmap_panel(column,{texture="armor", hu37_armor_icon="level_5", hu37_fallback_text="Armor"})
local second,b = owner:_add_bitmap_panel(column,{texture="armor", hu37_armor_icon="level_5", hu37_fallback_text="Armor"})
-- Previously second child used the parent's y twice and overlapped later rows.
assert(first:y()==0 and second:y()==84 and math.abs(b:y()+b:h()/2-50.5)<0.01)
assert(a.crop[1]==28 and b.crop[1]==28)
assert(b:bottom()<=second:h() and b:y()>=0)
local hrow=object(nil,{w=0,h=64},"panel")
local drow,dice,kind=owner:_add_bitmap_panel_row(hrow,{hu37_crew_icon="dice",hu37_fallback_text="Random"},64,64)
assert(kind=="art" and #dice.rects>0 and hrow:w()==64)
-- Real Character Priority population, not just calling a renderer that
-- was manually installed by a test. Reproduce the reported fallback:
-- no modern texture, stale/absent generic icon helpers, all profiles random.
local function verify_original_dice(row)
    local source_hex=read("tests/fixtures/dice_alpha.hex"):gsub("%s","")
    local source=source_hex:gsub("%x%x",function(v)return string.char(tonumber(v,16))end)
    local pixels={}
    for _,r in ipairs(row.rects) do
        assert(r.x%1==0 and r.y%1==0 and r.w%1==0 and r.h%1==0)
        for y=r.y,r.y+r.h-1 do
            for x=r.x,r.x+r.w-1 do
                local i=y*64+x+1
                assert(not pixels[i],"dice rectangles overlap")
                pixels[i]=math.floor(r.alpha*255+0.5)
            end
        end
    end
    for y=0,63 do
        for x=0,63 do
            assert((pixels[y*64+x+1] or 0)==source:byte(y*64+x+1))
        end
    end
end
verify_original_dice(dice)
local generic=HenchmenU37.create_crew_art
local saved_db=DB
CriminalsManager={MAX_NR_TEAM_AI=3}
managers.blackmarket={preferred_henchmen=function() return nil end}
for _,mode in ipairs({"missing","stale","error"}) do
    if mode=="missing" then
        HenchmenU37.create_crew_art=nil
    elseif mode=="stale" then
        HenchmenU37.create_crew_art=function()return nil end
    else
        HenchmenU37.create_crew_art=function()error("old art renderer must never be called for a dice")end
    end
    DB={has=function()error("random must never query missing modern texture") end}
    local priority=object(nil,{w=0,h=64},"panel")
    local images=owner:_populate_character_priority_row(priority,64)
    assert(#images==0 and #priority.children==3 and priority:w()==192)
    for i,row in ipairs(priority.children) do
        assert(row.x0==(i-1)*64 and row.kind=="panel" and #row.rects==754 and #row.children==0)
        verify_original_dice(row)
    end
end
HenchmenU37.create_crew_art=generic
DB=saved_db
local crow,portrait,c_kind=owner:_add_bitmap_panel_row(hrow,{texture="character",hu37_fallback_text="Character"},64,64)
assert(c_kind=="bitmap" and crow:x()==64 and portrait:x()+portrait:w()/2==32)
local missing,label,fallback=owner:_add_bitmap_panel_row(hrow,{hu37_crew_icon="not_present",hu37_fallback_text="Random"},64,64)
assert(fallback=="text" and label:x()+label:w()/2==32)

BlackMarketGuiSlotItem = {
    texture_loaded_clbk=function(self,id)
        self._bitmap=self._panel:bitmap({texture=id})
        self._bitmap:set_size(20,20)
    end,
    set_highlight=function(self) self.native_highlight=true end
}
_hu37_has_method=function(c,n) return type(c[n])=="function" end
run(between(compat,"-- The old stock armor art","-- U37 sizes text fields"))
local slot={_panel=object(nil,{w=180,h=100},"panel"),_data={hu37_armor_icon="level_5",hu37_icon_fallback="Armor"}}
BlackMarketGuiSlotItem.texture_loaded_clbk(slot,"armor")
local bmp=slot._bitmap
assert(bmp.crop[1]==28 and bmp.crop[3]==199)
assert(bmp:h()>50 and bmp:y()>24 and bmp:bottom()<100)
local small_h=bmp:h()
BlackMarketGuiSlotItem.set_highlight(slot,true,true)
assert(slot._bitmap==bmp and bmp:h()>small_h and bmp:bottom()<100 and bmp:y()>24)
BlackMarketGuiSlotItem.set_highlight(slot,false,true)
assert(math.abs(bmp:h()-small_h)<1e-6 and #slot._panel.children==1)
local native={_panel=object(nil,{w=180,h=100},"panel"),_data={category="armors"}}
BlackMarketGuiSlotItem.texture_loaded_clbk(native,"armor")
BlackMarketGuiSlotItem.set_highlight(native,true,true)
assert(native.native_highlight and native._bitmap:h()==20 and not native._bitmap.crop)
print("PASS: original random dice, nonoverlapping loadout rows, crop and aspect for crew armor, native player armor unchanged")
