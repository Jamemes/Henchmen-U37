-- Original crew GUI artwork extracted from the user's guis.zip.
-- Modern atlas layout: 512x512, 128x128 cells, left-to-right / top-to-bottom.
-- Register using the supported SuperBLT-CUS / Diesel texture loader;
-- keep valid native U37 placeholders when the asset loader is unavailable.
HenchmenU37 = HenchmenU37 or {}

local assets = {
    abilities = {path = "guis/textures/pd2/henchmen_u37/ai_abilities", file = "guis/dlcs/mom/textures/pd2/ai_abilities.dds"},
    skills = {path = "guis/textures/pd2/henchmen_u37/ai_skills", file = "guis/dlcs/mom/textures/pd2/ai_skills.dds"},
    mouse = {path = "guis/textures/pd2/henchmen_u37/mouse_buttons", file = "guis/textures/pd2/mouse_buttons.dds"},
    menu = {path = "guis/textures/pd2/henchmen_u37/crewmanagement_icon", file = "guis/dlcs/mom/textures/pd2/crewmanagement_icon.dds"}
}

local function _has_texture(path)
    if not DB or type(DB.has) ~= "function" or not Idstring then return false end
    local ok, has = pcall(function()
        return DB:has(Idstring("texture"), Idstring(path))
    end)
    return ok and has == true
end

local function _register_texture(mod_path, data)
    if _has_texture(data.path) then return true end
    if not Idstring or type(mod_path) ~= "string" then return false end
    local path = mod_path .. "assets/" .. data.file
    local file = io.open(path, "rb")
    if not file then return false end
    file:close()

    local ext, id = Idstring("texture"), Idstring(data.path)
    local manager = BLT and BLT.AssetManager
    if manager and type(manager.CreateEntry) == "function" then
        pcall(function() manager:CreateEntry(id, ext, path) end)
    end
    if not _has_texture(data.path) and DB and type(DB.create_entry) == "function" then
        pcall(function() DB:create_entry(ext, id, path) end)
    end
    return _has_texture(data.path)
end

local skill_ids = {
    "crew_healthy", "crew_sturdy", "crew_evasive", "crew_motivated",
    "crew_regen", "crew_quiet", "crew_generous", "crew_eager"
}
local ability_ids = {
    "crew_inspire", "crew_scavenge", "crew_interact", "crew_ai_ap_ammo",
    "crew_ai_cable_ties", "crew_ai_flashbang", "crew_ai_counter_strike", "crew_ai_counter_tase"
}

local function _register_atlas(icons, definitions, definitions_by_cell, prefix, texture)
    for index, definition_id in ipairs(definitions_by_cell) do
        local name = "hu37_" .. prefix .. "_" .. index
        icons[name] = {
            texture = texture,
            texture_rect = {((index - 1) % 4) * 128, math.floor((index - 1) / 4) * 128, 128, 128}
        }
        if definitions and definitions[definition_id] then
            definitions[definition_id].icon = name
        end
    end
end

function HenchmenU37.ensure_crew_icons(mod_path)
    local td = tweak_data
    if not td or not td.hud_icons or not td.upgrades then return false end
    local icons = td.hud_icons

    local has_skills = _register_texture(mod_path, assets.skills)
    if has_skills then
        _register_atlas(icons, td.upgrades.crew_skill_definitions, skill_ids, "skill", assets.skills.path)
    end

    local has_abilities = _register_texture(mod_path, assets.abilities)
    if has_abilities then
        _register_atlas(icons, td.upgrades.crew_ability_definitions, ability_ids, "ability", assets.abilities.path)
    end

    if _register_texture(mod_path, assets.mouse) then
        icons.mouse_left_click = {texture = assets.mouse.path, texture_rect = {1, 1, 17, 23}}
        icons.mouse_scroll_wheel = {texture = assets.mouse.path, texture_rect = {35, 1, 17, 23}}
    end

    if _register_texture(mod_path, assets.menu) then
        HenchmenU37.crew_menu_icon = assets.menu.path
    end
    return has_skills and has_abilities
end
