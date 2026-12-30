-- Regression: explicit per-crew default row, persistence, stock resources.
local paths = arg and arg[0] or ""
local root = paths:match("^(.*[/\\])tests[/\\]") or "./"
unpack = unpack or table.unpack
Hooks = {PostHook=function() end}
BlackMarketManager = {_get_concealment=function() end}
CrewManagementGui = nil
class = function() return {} end
WalletGuiObject = {}
MenuCallbackHandler = {}
MenuSceneManager = {}
BlackMarketGui = {identifiers={weapon="weapon",mask="mask"}}
CriminalsManager = {convert_old_to_new_character_workname=function(name)
    return ({russian="dallas",american="hoxton",german="wolf",spanish="chains"})[name] or name
end}
Idstring=function(s) return s end
Application={error=function(_,msg) error(msg) end}
function alive(u) return u ~= nil end
function deep_clone(v)
    if type(v) ~= "table" then return v end
    local copy={}; for k,x in pairs(v) do copy[k]=deep_clone(x) end; return copy
end
string.split=function(s,sep,preserve)
    local out,start={},1
    while true do
        local at=s:find(sep,start,true)
        local part=at and s:sub(start,at-1) or s:sub(start)
        if preserve or part~="" then out[#out+1]=part end
        if not at then break end; start=at+#sep
    end
    return out
end
tweak_data={
    menu={},weapon={factory={wpn_fps_ass_akm={},rifle_npc={uses_parts={"barrel"}}},akm={name_id="bm_w_akm",category="assault_rifle"},rifle={category="assault_rifle"}},
    blackmarket={characters={},armors={},masks={
        character_locked={name_id="bm_msk_character_locked",dallas="stock_dallas",wolf="stock_wolf"},
        dallas={unit="stock_dallas"},wolf={unit="stock_wolf"},custom={unit="custom_path"}
    }},gui={MAX_MASK_SLOTS=72},upgrades={},
    lootdrop={global_values={}}
}
local player_masks={[1]={mask_id="character_locked",blueprint={}},[2]={mask_id="custom",blueprint={pattern={id="pattern"}}}}
local player_weapons={[3]={weapon_id="rifle",factory_id="rifle",blueprint={"barrel"}}}
local market=setmetatable({_globals={},_global={_selected_henchmen={{},{},{}},weapons={rifle={unlocked=true,level=0}}},_defaults={henchman={}}}, {__index=BlackMarketManager})
function market:get_crafted_category(cat) return cat=="masks" and player_masks or player_weapons end
function market:get_crafted_category_slot(cat,slot) return self:get_crafted_category(cat)[slot] end
function market:is_mask_slot_unlocked(slot) return slot==2 end
function market:get_mask_name_by_category_slot() return "Custom" end
function market:get_weapon_name_by_category_slot() return "Rifle" end
managers={
    blackmarket=market,
    localization={exists=function() return true end,text=function(_,id)return id end},
    weapon_factory={get_weapon_id_by_factory_id=function(_,id) return id=="wpn_fps_ass_akm" and "akm" or "rifle" end,
        blueprint_to_string=function() return "1 " end,unpack_blueprint_from_string=function() return {"barrel"} end}
}
dofile(root.."hooks/blackmarketmanager.lua")
dofile(root.."hooks/crewmanagementgui.lua")
dofile(root.."hooks/crewmanagementgui_compat.lua")
local crew=setmetatable({_hu37_get_henchmen_character=function() return "russian" end,reload=function()end}, {__index=CrewManagementGui})
local inventory={
    populate_masks=function(_,data)
        data[1]={name="character_locked",slot=1,unlocked=false}
        data[2]={name="custom",slot=2,unlocked=true}
    end,
    populate_weapon_category=function(_,cat,data) data[1]={name="rifle",slot=3,category=cat,unlocked=true} end,
    reload=function()end
}
local rows={};crew:populate_masks(1,rows,inventory)
assert(rows[1].hu37_default_mask and rows[1].equipped and rows[1].unlocked)
assert(rows[2].buttons[1]=="m_equip")
crew:select_mask(1,rows[2],inventory)
local loadout=market:henchman_loadout(1)
assert(loadout.mask=='custom' and loadout.mask_slot==2)
assert(loadout.mask_blueprint~=player_masks[2].blueprint)
rows={};crew:populate_masks(1,rows,inventory)
assert(rows[1].buttons[1]=="m_equip")
crew:select_mask(1,rows[1],inventory)
assert(loadout.mask=="character_locked" and loadout.mask_slot==nil and loadout.mask_blueprint==nil)
assert(market:set_henchman_mask(1,1)) -- Native default row works even if local inventory slot is locked.
assert(market:henchman_loadout(1).mask=="character_locked")
local payload=HenchmenU37.serialize_loadout(1,loadout)
local restored=HenchmenU37.deserialize_loadout(payload)
assert(restored.mask=="character_locked" and restored.mask_blueprint==nil)
local path1,id1=HenchmenU37.resolve_mask_unit("russian","character_locked")
local path2,id2=HenchmenU37.resolve_mask_unit("german","character_locked")
assert(path1=="stock_dallas" and path2=="stock_wolf" and id1==id2 and id1=="character_locked")
assert(player_masks[1].mask_id=="character_locked" and player_masks[2].blueprint.pattern.id=="pattern")
assert(HenchmenU37.get_default_weapon_id("russian",2)=="akm")
rows={override_slots={3,3}};crew:populate_primaries(1,rows,inventory)
assert(rows[1].hu37_default_weapon and rows[1].slot==0 and rows[1].equipped)
crew:select_weapon(1,rows[2],inventory)
assert(loadout.primary=="rifle_npc" and loadout.primary_slot==3)
rows={override_slots={3,3}};crew:populate_primaries(1,rows,inventory)
assert(rows[1].buttons[1]=="w_equip")
crew:select_weapon(1,rows[1],inventory)
assert(loadout.primary==nil and loadout.primary_slot==nil)
assert(player_weapons[3].factory_id=="rifle" and player_weapons[3].blueprint[1]=="barrel")
print("crew default selection and persistence: PASS")
