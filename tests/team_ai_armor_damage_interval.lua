-- U37 host damage entry points: native bullet path respects the classic
-- larger-hit exception, while the sync path originally bypassed the timer.
local t=0
local rates={0,.04,.08,.12,.18,.25,.35}
local player_timer={time=function()return t end}
TimerManager={game=function()return player_timer end}
managers={player={player_timer=function()return player_timer end}}
Network={is_server=function()return true end}
alive=function(u)return u~=nil end
tweak_data={blackmarket={armors={}},upgrades={henchman_armor_damage_interval=rates,henchman_armor_stagger_resistance={0,.15,.3,.45,.6,.8,1}}}
for i=1,7 do tweak_data.blackmarket.armors["level_"..i]={upgrade_level=i} end
PlayerDamage={}
function PlayerDamage._chk_dmg_too_soon(self,damage)
    return damage<=self._last_received_dmg and self._next_allowed_dmg_t>t
end
TeamAIDamage={}
function TeamAIDamage:get_damage_type()return self.native_hurt end
function TeamAIDamage:_cannot_take_damage()return self.invulnerable end
function TeamAIDamage:_apply_damage(data,result)
    self.hits=self.hits+1
    self.health=self.health-data.damage
    return data.damage,data.damage
end
function TeamAIDamage:damage_bullet(data)
    if self:_cannot_take_damage() or PlayerDamage._chk_dmg_too_soon(self,data.damage) then return end
    local _,damage=self:_apply_damage(data,{variant="bullet"})
    self._next_allowed_dmg_t=t+self._dmg_interval
    self._last_received_dmg_t=t
    self._last_received_dmg=damage
    return {variant="bullet"}
end
function TeamAIDamage:sync_damage_bullet(attacker,damage)
    if self:_cannot_take_damage() then return end
    self:_apply_damage({damage=damage*self._HEALTH_TOTAL_PERCENT},{variant="bullet"})
end
function TeamAIDamage:damage_melee(data)
    self:_apply_damage(data,{variant="melee"})
    self._next_allowed_dmg_t=t+self._dmg_interval
    self._last_received_dmg_t=t
end
function TeamAIDamage:damage_explosion(data)
    self:_apply_damage(data,{variant="explosion"})
end
function TeamAIDamage:damage_mission(data) self:_apply_damage(data,{variant="explosion"}) end
function TeamAIDamage:damage_tase()return {variant="tase"} end
function TeamAIDamage:clbk_exit_to_incapacitated()end
function TeamAIDamage:on_tase_ended()end
function TeamAIDamage:_clear_damage_transition_callbacks()end
CopDamage={}
dofile("hooks/teamai_damage.lua")
local function new(level,native)
    local base={_hu37_armor_variant=level and "level_"..level}
    local unit={base=function()return base end}
    return setmetatable({_unit=unit,_dmg_interval=native or 0,_next_allowed_dmg_t=-100,
        _last_received_dmg=0,_HEALTH_TOTAL_PERCENT=2,health=1000,hits=0},{__index=TeamAIDamage}),base
end
for level,interval in ipairs(rates) do
    t=100
    local bot=new(level)
    assert(bot:damage_bullet({damage=10}))
    assert(math.abs(bot._dmg_interval-interval)<1e-8)
    if interval>0 then
        t=100+interval/2
        assert(not bot:damage_bullet({damage=10}))
        assert(bot.hits==1)
        assert(bot:damage_bullet({damage=11}),"stronger hit must pass")
        assert(bot.hits==2)
        t=t+interval+0.0001
        assert(bot:damage_bullet({damage=10}))
    else
        assert(bot:damage_bullet({damage=10}),"suit should retain the base interval")
    end
end

-- Host sync uses granularity units and sets the same cooldown as direct hits.
t=100
local bot,base=new(7)
bot:sync_damage_bullet(nil,5)
assert(bot.hits==1 and bot._last_received_dmg==10)
assert(math.abs(bot._next_allowed_dmg_t-100.35)<1e-8)
t=100.1
assert(not bot:damage_bullet({damage=10}))
bot:sync_damage_bullet(nil,5)
assert(bot.hits==1)
bot:sync_damage_bullet(nil,6)
assert(bot.hits==2 and bot._last_received_dmg==12)
t=100.46
bot:sync_damage_bullet(nil,5)
assert(bot.hits==3)
-- Direct -> sync must share the same cooldown.
t=100.82
assert(bot:damage_bullet({damage=10}))
bot:sync_damage_bullet(nil,5)
assert(bot.hits==4)
-- Mission/explosion/melee damage is still applied, independent of bullet cooldown.
bot:damage_melee({damage=7})
bot:damage_explosion({damage=50})
bot:damage_mission({damage=10})
assert(bot.hits==7)
-- Selection removal immediately restores the original interval.
base._hu37_armor_variant="level_1"
assert(bot:damage_bullet({damage=10}))
assert(bot._dmg_interval==0)
-- Unknown armor, no armor and modded native interval remain safe.
local invalid,x=new(99,.2)
assert(invalid:_hu37_refresh_armor_damage_interval()==0 and invalid._dmg_interval==.2)
x._hu37_armor_variant=nil
x._hu37_loadout={armor_variant="level_3"}
assert(math.abs(invalid:_hu37_refresh_armor_damage_interval()-.08)<1e-8)
assert(math.abs(invalid._dmg_interval-.28)<1e-8)
invalid:_hu37_refresh_armor_damage_interval()
assert(math.abs(invalid._dmg_interval-.28)<1e-8)
-- Invulnerable targets and ordinary suit remote-hit path retain native behavior.
local protected=new(7)
protected.invulnerable=true
protected:sync_damage_bullet(nil,5)
assert(protected.hits==0 and protected._last_received_dmg_t==nil)
local suit=new(1)
suit:sync_damage_bullet(nil,5);suit:sync_damage_bullet(nil,5)
assert(suit.hits==2 and suit._last_received_dmg_t==nil)
-- For every possible ordinary result, increasing armor cannot increase
-- animation severity with the same random sample; ICTV rejects all flinches.
local old_random=math.random
local rank={dmg_rcv=0,light_hurt=1,hurt=2,heavy_hurt=3,expl_hurt=3}
for _,kind in ipairs({"dmg_rcv","light_hurt","hurt","heavy_hurt","expl_hurt"}) do
    for _,roll in ipairs({.05,.25,.5,.75,.95}) do
        math.random=function()return roll end
        local previous=4
        for level=1,7 do
            local target=new(level)
            target.native_hurt=kind
            local reaction=target:get_damage_type(10,"bullet")
            assert(rank[reaction]<=previous)
            previous=rank[reaction]
            if level==1 then assert(reaction==kind) end
            if level==7 then assert(reaction=="dmg_rcv") end
        end
    end
end
math.random=old_random
local target=new(7)
for _,kind in ipairs({"fatal","bleedout","death","stun","counter_tased","none"}) do
    target.native_hurt=kind
    assert(target:get_damage_type(10,"bullet")==kind)
end
print("PASS: 7 armor intervals (0 to 0.35), host sync/direct, hit exceptions, all armor stagger tiers, ICTV no ordinary hurt animations, special damage preserved")
