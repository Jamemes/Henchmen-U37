-- Original crew GUI artwork extracted from the user's guis.zip.
-- Modern atlas layout: 512x512, 128x128 cells, left-to-right / top-to-bottom.
-- Register using the supported SuperBLT-CUS / Diesel texture loader;
-- keep valid native U37 placeholders when the asset loader is unavailable.
HenchmenU37 = HenchmenU37 or {}

local assets = {
    abilities = {path = "guis/textures/pd2/henchmen_u37/ai_abilities", file = "guis/dlcs/mom/textures/pd2/ai_abilities.dds"},
    skills = {path = "guis/textures/pd2/henchmen_u37/ai_skills", file = "guis/dlcs/mom/textures/pd2/ai_skills.dds"},
    mouse = {path = "guis/textures/pd2/henchmen_u37/mouse_buttons", file = "guis/textures/pd2/mouse_buttons.dds"},
    menu = {path = "guis/textures/pd2/henchmen_u37/crewmanagement_icon", file = "guis/dlcs/mom/textures/pd2/crewmanagement_icon.dds"},
    empty = {path = "guis/textures/pd2/henchmen_u37/add_icon", file = "guis/textures/pd2/add_icon.dds"}
}

local function _has_texture(path)
    if not DB or type(DB.has) ~= "function" or not Idstring then return false end
    local ok, has = pcall(function()
        return DB:has(Idstring("texture"), Idstring(path))
    end)
    return ok and has == true
end

-- DB registration exposes the file name but does not populate Diesel 2's
-- texture cache. U37.1 MenuComponentManager:retrieve_texture delegates to
-- TextureCache:retrieve(Idstring, "NORMAL"). These five small GUI textures
-- are shared across menu instances, so retain a single cache reference each
-- for this Lua/game session. Do not retain another reference on every reopen.
local cached = {}

local function _register_texture(mod_path, data)
    if cached[data.path] and _has_texture(data.path) then return true end
    if not Idstring or type(mod_path) ~= "string" then return false end

    local ext, id = Idstring("texture"), Idstring(data.path)
    if not _has_texture(data.path) then
        local path = mod_path .. "assets/" .. data.file
        local file = io.open(path, "rb")
        if not file then return false end
        file:close()

        -- SuperBLT-CUS: CreateEntry(path, extension, local file);
        -- native Diesel: create_entry(extension, path, local file).
        local manager = BLT and BLT.AssetManager
        if manager and type(manager.CreateEntry) == "function" then
            pcall(function() manager:CreateEntry(id, ext, path) end)
        end
        if not _has_texture(data.path) and DB and type(DB.create_entry) == "function" then
            pcall(function() DB:create_entry(ext, id, path) end)
        end
        if not _has_texture(data.path) then return false end

        -- The classic BeardLib FileManager uses reload_textures after adding
        -- texture entries; some older Diesel builds do not export it.
        if Application and type(Application.reload_textures) == "function" then
            pcall(function() Application:reload_textures({id}) end)
        end
    end

    if not TextureCache or type(TextureCache.retrieve) ~= "function" then return false end
    local ok, result = pcall(function()
        return TextureCache:retrieve(id, "NORMAL")
    end)
    -- Native retrieval can return nil on success; explicit false/error means
    -- that rendering with the injected icon would be unsafe.
    if not ok or result == false then return false end
    cached[data.path] = true
    return true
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
    -- The actual crew skill/ability artwork is rendered without any texture
    -- dependency; load the generated alpha-mask geometry before GUI creation.
    if not HenchmenU37.has_crew_art and type(mod_path) == "string" then
        local ready, masks = pcall(dofile, mod_path .. "hooks/crew_icon_masks.lua")
        if ready and type(masks) == "table" then
            local loaded, install = pcall(dofile, mod_path .. "hooks/crew_icon_art.lua")
            if loaded and type(install) == "function" then
                pcall(install, masks)
            end
        end
    end
    local td = tweak_data
    if not td or not td.hud_icons or not td.upgrades then return false end
    local icons = td.hud_icons

    local has_art = HenchmenU37.has_crew_art and HenchmenU37.has_crew_art("crew_healthy")
        and HenchmenU37.has_crew_art("crew_inspire")
    -- On the verified native GUI path these atlases are not loaded at all.
    -- Retain the prior bitmap implementation only if the helper is absent.
    local has_skills = has_art or _register_texture(mod_path, assets.skills)
    if has_skills and not has_art then
        _register_atlas(icons, td.upgrades.crew_skill_definitions, skill_ids, "skill", assets.skills.path)
    end

    local has_abilities = has_art or _register_texture(mod_path, assets.abilities)
    if has_abilities and not has_art then
        _register_atlas(icons, td.upgrades.crew_ability_definitions, ability_ids, "ability", assets.abilities.path)
    end

    if _register_texture(mod_path, assets.mouse) then
        icons.mouse_left_click = {texture = assets.mouse.path, texture_rect = {1, 1, 17, 23}}
        icons.mouse_scroll_wheel = {texture = assets.mouse.path, texture_rect = {35, 1, 17, 23}}
    end

    if _register_texture(mod_path, assets.menu) then
        HenchmenU37.crew_menu_icon = assets.menu.path
    end
    HenchmenU37.crew_empty_icon = not has_art and _register_texture(mod_path, assets.empty) and assets.empty.path or nil
    return has_skills and has_abilities
end
