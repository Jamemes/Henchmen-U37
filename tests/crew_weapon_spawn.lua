-- Reproduce Wolf's actual U37.1 stock slot: MP5 is native selection 1 but
-- logically the sole primary. Also cover factory assignment and AI recovery.
local function read(path)local f=assert(io.open(path,"rb"));local s=f:read("*a");f:close();return s end
local function excerpt(s,a,b)local i=assert(s:find(a,1,true));local j=assert(s:find(b,i+#a,true));return s:sub(i,j-1)end
local function run(s) assert((loadstring or load)(s))() end
Idstring=function(x)return x end
alive=function(x)return type(x)=="table" and not x.deleted end
Vector3=function()return {} end
Rotation=Vector3
Network={is_server=function()return true end}
Application={error=function()end}
local created,deleted=0,0
local gun_defs={mp5={slot=1,usage="smg"},ak={slot=2,usage="rifle"},pistol={slot=1,usage="pistol"},
    custom_smg={slot=1,usage="smg"},custom_rifle={slot=2,usage="rifle"},invalid={slot=2,usage="unknown"}}
local function weapon(name)
    local def=assert(gun_defs[name])
    local base={_use={selection_index=def.slot}}
    function base:get_use_data()return self._use end
    function base:weapon_tweak_data()return {usage=def.usage}end
    function base:set_factory_data(id)self._factory_id=id end
    function base:assemble_from_blueprint(id,b)self.bp=table.concat(b,",")end
    function base:assemble(id)self.bp="base"end
    function base:blueprint_to_string()return self.bp end
    function base:setup()end
    function base:check_npc()end
    local w={}
    function w:base()return base end
    function w:name()return name end
    function w:set_slot()self.deleted=true end
    return w
end
World={spawn_unit=function(_,name)if name=="missing" then return nil end;created=created+1;return weapon(name)end,
    delete_unit=function(_,w)w.deleted=true;deleted=deleted+1 end}
local ranges={smg={range={close=10}},rifle={range={close=20}},pistol={range={close=5}}}
local function char(primary,secondary)
    return {weapon={weapons_of_choice={primary=primary,secondary=secondary},smg=ranges.smg,rifle=ranges.rifle,pistol=ranges.pistol}}
end
tweak_data={character={german=char("mp5"),american=char("ak","pistol")},
    blackmarket={armors={}},weapon={factory={custom_npc={unit="custom_smg"},secondary_npc={unit="custom_rifle"},
        fail_npc={unit="missing"},bad_usage_npc={unit="invalid"}},custom={},secondary={},fail={},bad_usage={}}}
managers={player={has_category_upgrade=function()return false end},slot={get_mask=function()return 1 end},
    dyn_resource={DYN_RESOURCES_PACKAGE="p",load=function()end,is_resource_ready=function()return true end},
    weapon_factory={get_default_blueprint_by_factory_id=function()return {"base"}end,
        unpack_blueprint_from_string=function(_,id,s)return {s}end},criminals={character_name_by_unit=function()return nil end}}
TeamAIInventory={}
function TeamAIInventory:equipped_selection()return self._equipped_selection end
function TeamAIInventory:equipped_unit()local i=self:equipped_selection();return i and self._available_selections[i].unit end
function TeamAIInventory:is_selection_available(i)return self._available_selections[i]~=nil end
function TeamAIInventory:equip_selection(i)if self._available_selections[i] then self._equipped_selection=i;return true end end
function TeamAIInventory:remove_selection(i) self._available_selections[i]=nil;if self._equipped_selection==i then self._equipped_selection=nil end end
function TeamAIInventory:_call_listeners()end
function TeamAIInventory:add_unit(w,equip)
    local i=w:base():get_use_data("npc").selection_index
    if self._available_selections[i] then
        equip=equip or self._equipped_selection==i
        World:delete_unit(self._available_selections[i].unit);self:remove_selection(i)
    end
    self._available_selections[i]={unit=w}
    if equip then self:equip_selection(i) end
end
function TeamAIInventory:add_unit_by_name(name,equip)self:add_unit(World:spawn_unit(name),equip)end
function TeamAIInventory:_unload_mask()end
CopInventory={add_unit=TeamAIInventory.add_unit}
HuskTeamAIInventory=setmetatable({synch_equipped_weapon=function(self)self.native_sync=true end,
    _get_weapon_name_from_sync_index=function()return "mp5" end},{__index=TeamAIInventory})
dofile("hooks/teamaiinventory.lua")
dofile("hooks/huskteamaiinventory.lua")

function HenchmenU37.apply_armor_variant()end
function HenchmenU37.apply_character_appearance()end
local s=read("hooks/blackmarketmanager.lua")
run('local function _safe_factory_id(id)return tweak_data.weapon.factory[id]~=nil end\n'..
    excerpt(s,"function HenchmenU37._apply_factory_weapon(","function HenchmenU37.apply_armor_variant(")..
    excerpt(s,"function HenchmenU37.apply_loadout(","Hooks:PostHook(BlackMarketManager,"))
local function new(name,husk)
    local base={_tweak_table=name}
    -- Reproduce the U37 husk base method, which ignores a secondary argument.
    function base:default_weapon_name(choice)
        if husk then choice="primary" end
        return tweak_data.character[name].weapon.weapons_of_choice[choice]
    end
    local unit={base=function()return base end,brain=function()return {SO_access=function()return 1 end}end}
    local inv=setmetatable({_unit=unit,_available_selections={}},{__index=husk and HuskTeamAIInventory or TeamAIInventory})
    function unit:inventory()return inv end
    local c=tweak_data.character[name].weapon.weapons_of_choice
    inv:add_unit_by_name(c.primary,true);if c.secondary then inv:add_unit_by_name(c.secondary,false)end
    return unit,inv
end
local unit,inv=new("german")
local mp5=inv:equipped_unit()
HenchmenU37.apply_loadout(unit,{})
assert(inv:equipped_unit()==mp5 and inv._available_selections[1].unit==mp5 and not inv._available_selections[2])
assert(alive(mp5) and mp5:base()._hu37_crew_logical_slot==2)

-- A crafted primary with NPC physical slot 1 belongs in logical slot 2.
HenchmenU37.apply_loadout(unit,{primary="custom_npc",primary_weapon_id="custom"})
assert(inv:equipped_selection()==2 and inv:equipped_unit():name()=="custom_smg" and not inv._available_selections[1])
-- Reset after Infamy / locked weapons: return to a live original MP5.
HenchmenU37.apply_loadout(unit,{})
assert(inv:equipped_unit():name()=="mp5" and not inv._available_selections[2])

-- Wolf stock MP5 + crafted secondary whose native NPC index is 2:
-- stock primary moves to 2, secondary is assigned slot 1, both stay alive.
local stock=inv:equipped_unit()
HenchmenU37.apply_loadout(unit,{secondary="secondary_npc",secondary_weapon_id="secondary"})
assert(inv._available_selections[2].unit==stock and inv._available_selections[1].unit:name()=="custom_rifle")
assert(inv:equipped_unit()==stock)
-- A failed custom primary cannot remove the last gun.
HenchmenU37.apply_loadout(unit,{primary="fail_npc",primary_weapon_id="fail"})
assert(inv:equipped_unit():name()=="mp5" and alive(inv:equipped_unit()))
-- Missing equipped pointer and fully missing inventory both recover.
inv._equipped_selection=nil;assert(alive(inv:ensure_henchman_weapon()))
inv._available_selections={};inv._equipped_selection=1
assert(alive(inv:ensure_henchman_weapon()) and inv:equipped_unit():name()=="mp5")

-- Other crew stock primary and secondary remain intact.
local chains,c_inv=new("american")
HenchmenU37.apply_loadout(chains,{})
assert(c_inv._available_selections[2].unit:name()=="ak" and c_inv._available_selections[1].unit:name()=="pistol")

-- Husk base returns primary even for secondary; use exact character choices.
local remote,r_inv=new("german",true)
HenchmenU37.apply_loadout(remote,{secondary="secondary_npc",secondary_weapon_id="secondary"})
assert(r_inv:equipped_unit():name()=="mp5" and r_inv._available_selections[1].unit:name()=="custom_rifle")
local before=created
r_inv:synch_equipped_weapon(1,"")
assert(created==before and r_inv:equipped_unit():name()=="mp5" and r_inv:equipped_selection()==2)

-- Confirm both actual AI logic entry points can recover a missing weapon
-- and replace an invalid weapon-range mapping before native enter/update.
local calls=0
local function logic()
 return {enter=function(data)
    assert(alive(data.unit:inventory():equipped_unit()));data.internal_data={weapon_range=nil}
 end,update=function(data)
    assert(data.internal_data.weapon_range.close);calls=calls+1
 end}
end
TeamAILogicTravel=logic();TeamAILogicAssault=logic()
TimerManager={game=function()return{time=function()return 1 end}end}
dofile("hooks/teamai_weapon_guard.lua")
for _,l in ipairs({TeamAILogicTravel,TeamAILogicAssault}) do
    inv._available_selections={};inv._equipped_selection=nil
    local data={unit=unit,char_tweak=tweak_data.character.german,t=1,internal_data={}}
    l.enter(data,"travel",nil);l.update(data)
    assert(data.internal_data.weapon_range==ranges.smg.range)
end
assert(calls==2)
HenchmenU37.apply_loadout(unit,{primary="bad_usage_npc",primary_weapon_id="bad_usage"})
assert(inv:equipped_unit():name()=="invalid")
local recovery={unit=unit,char_tweak=tweak_data.character.german,t=2,internal_data={}}
TeamAILogicAssault.enter(recovery,"assault",nil)
TeamAILogicAssault.update(recovery)
assert(inv:equipped_unit():name()=="mp5" and recovery.internal_data.weapon_range==ranges.smg.range)
print("PASS: native Wolf MP5, empty secondary, custom slot collisions, failed factories, stale inventory, husk sync and assault/travel weapon_range recovery")
