-- Run from the mod root: lua tests/crew_icons.lua
local original_open = io.open
local created = {}
local tracked_files = {}
local calls = 0

function Idstring(s) return s end
DB = {
    has = function(self, ext, id)
        assert(ext == "texture")
        return created[id] == true
    end,
    create_entry = function(self, ext, id, file)
        assert(ext == "texture" and file:match("%.dds$"))
        created[id] = true
        calls = calls + 1
    end
}
BLT = {AssetManager = {CreateEntry = function(self, id, ext, file)
    assert(ext == "texture" and file:match("%.dds$"))
    created[id] = true
    calls = calls + 1
end}}
io.open = function(path, mode)
    assert(path:match("assets/guis/") and mode == "rb")
    tracked_files[path] = true
    return {close = function() end}
end

-- The helper loads before tweak_data is constructed; no globals required yet.
dofile("hooks/crew_icons.lua")
assert(not HenchmenU37.ensure_crew_icons("mods/Henchmen/"))

tweak_data = {
    hud_icons = {},
    upgrades = {
        crew_skill_definitions = {
            crew_regen = {icon = "old"}, crew_healthy = {icon = "old"}, crew_eager = {icon = "old"}
        },
        crew_ability_definitions = {
            crew_ai_counter_tase = {icon = "old"}, crew_ai_counter_strike = {icon = "old"}
        }
    }
}
assert(HenchmenU37.ensure_crew_icons("mods/Henchmen/"))
local icons = tweak_data.hud_icons
local skills = tweak_data.upgrades.crew_skill_definitions
local abilities = tweak_data.upgrades.crew_ability_definitions
assert(calls == 4)
for _, path in ipairs({
    "guis/dlcs/mom/textures/pd2/ai_abilities.dds",
    "guis/dlcs/mom/textures/pd2/ai_skills.dds",
    "guis/dlcs/mom/textures/pd2/crewmanagement_icon.dds",
    "guis/textures/pd2/mouse_buttons.dds"
}) do
    assert(tracked_files["mods/Henchmen/assets/" .. path])
end
for i = 1, 8 do
    for _, kind in ipairs({"skill", "ability"}) do
        local data = assert(icons["hu37_" .. kind .. "_" .. i])
        local r = data.texture_rect
        assert(r[1] == ((i - 1) % 4) * 128)
        assert(r[2] == math.floor((i - 1) / 4) * 128)
        assert(r[3] == 128 and r[4] == 128)
    end
end
assert(skills.crew_healthy.icon == "hu37_skill_1")
assert(skills.crew_regen.icon == "hu37_skill_5")
assert(skills.crew_eager.icon == "hu37_skill_8")
assert(abilities.crew_ai_counter_strike.icon == "hu37_ability_7")
assert(abilities.crew_ai_counter_tase.icon == "hu37_ability_8")
assert(not abilities.crew_ai_flashbang)
assert(icons.mouse_left_click.texture_rect[1] == 1)
assert(icons.mouse_scroll_wheel.texture_rect[1] == 35)
assert(HenchmenU37.crew_menu_icon)
assert(HenchmenU37.ensure_crew_icons("mods/Henchmen/"))
assert(calls == 4, "loaded textures must not register twice")

-- A CUS version without BLT AssetManager still uses the verified native DB API.
created = {}
BLT = nil
assert(HenchmenU37.ensure_crew_icons("mods/Henchmen/"))
assert(calls == 8)

-- An absent loader or file cannot replace a working fallback icon.
created = {}
DB.create_entry = nil
skills.crew_regen.icon = "fallback"
assert(not HenchmenU37.ensure_crew_icons("mods/Henchmen/"))
assert(skills.crew_regen.icon == "fallback")

io.open = original_open
print("crew_icons: load order, atlas coordinates, native registration, idempotency and unavailable-loader fallback passed")
