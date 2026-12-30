-- Native geometry renderer for the original DDS alpha masks. U37.1 can
-- report custom texture entries as loaded even when their bitmaps are invisible.
-- Keep the texture-independent path; filter the full source mask at the
-- actual display size instead of enlarging fixed 48 x 48 rectangles.
local SOURCE_SIZE = 128
local MAX_SIZE = 128
local LEVELS = 31
local CACHE_LIMIT = 3
local floor, min, max = math.floor, math.min, math.max

local function round(n)
    return floor(n + 0.5)
end

-- Area coverage filtering when shrinking; at native size each input
-- sample is preserved (only the alpha is quantized for geometry batching).
local function make_weights(size)
    local weights = {}
    local step = SOURCE_SIZE / size
    for p = 0, size - 1 do
        local lo, hi = p * step, (p + 1) * step
        local row = {}
        for s = floor(lo), min(SOURCE_SIZE - 1, math.ceil(hi) - 1) do
            local weight = (min(hi, s + 1) - max(lo, s)) / step
            if weight > 0 then
                row[#row + 1], row[#row + 2] = s, weight
            end
        end
        weights[p + 1] = row
    end
    return weights
end

local function sample_mask(source, size)
    local weights = make_weights(size)
    local horizontal = {}
    for y = 0, SOURCE_SIZE - 1 do
        local offset = y * SOURCE_SIZE + 1
        for x = 1, size do
            local weight, sum = weights[x], 0
            for i = 1, #weight, 2 do
                sum = sum + source:byte(offset + weight[i]) * weight[i + 1]
            end
            horizontal[y * size + x] = sum
        end
    end
    local pixels = {}
    for y = 1, size do
        local weight = weights[y]
        for x = 1, size do
            local sum = 0
            for i = 1, #weight, 2 do
                sum = sum + horizontal[weight[i] * size + x] * weight[i + 1]
            end
            pixels[(y - 1) * size + x] = min(LEVELS, max(0, round(sum * LEVELS / 255)))
        end
    end
    return pixels
end

-- Merge adjacent equal-alpha runs vertically. All rectangles are disjoint
-- and share their edges exactly, so no cracks or double-blended pixels.
local function make_rects(source, size)
    local pixels = sample_mask(source, size)
    local active, result = {}, {}
    for y = 0, size - 1 do
        local next_active, x = {}, 0
        while x < size do
            local value = pixels[y * size + x + 1]
            local first = x
            x = x + 1
            while x < size and pixels[y * size + x + 1] == value do x = x + 1 end
            if value > 0 then
                local width = x - first
                local key = ((first * size + width - 1) * LEVELS) + value
                local run = active[key] or {first, y, width, 0, value}
                active[key] = nil
                run[4] = run[4] + 1
                next_active[key] = run
            end
        end
        for _, run in pairs(active) do result[#result + 1] = run end
        active = next_active
    end
    for _, run in pairs(active) do result[#result + 1] = run end
    return result
end

-- U37 MenuComponentManager's primary workspace is layout_workspace(),
-- using GuiDataManager:safe_scaled_size() (virtual width and real pixels).
-- The root of both the native inventory and the crew GUI uses this workspace.
local function screen_scale()
    local gui = managers and managers.gui_data
    if gui and type(gui.safe_scaled_size) == "function" then
        local ok, info = pcall(gui.safe_scaled_size, gui)
        if ok and type(info) == "table" and type(info.on_screen_width) == "number"
            and type(info.w) == "number" and info.w > 0 and info.on_screen_width > 0 then
            return info.on_screen_width / info.w, info.x or 0, info.y or 0
        end
    end
    return 1, 0, 0
end

local function install(masks)
    HenchmenU37 = HenchmenU37 or {}
    local decoded, cache = {}, {}

    function HenchmenU37.has_crew_art(id)
        return masks[id] ~= nil
    end

    local function rectangles_for(id, size)
        local entries = cache[id]
        if not entries then entries = {}; cache[id] = entries end
        for i, entry in ipairs(entries) do
            if entry.size == size then
                table.remove(entries, i)
                entries[#entries + 1] = entry
                return entry.rects
            end
        end
        local source = decoded[id]
        if not source then
            source = masks[id]:gsub("%s", ""):gsub("%x%x", function(pair)
                return string.char(tonumber(pair, 16))
            end)
            assert(#source == SOURCE_SIZE * SOURCE_SIZE, "Invalid crew mask")
            decoded[id] = source
        end
        local rects = make_rects(source, size)
        entries[#entries + 1] = {size = size, rects = rects}
        if #entries > CACHE_LIMIT then table.remove(entries, 1) end
        return rects
    end

    -- Native U37.1 slot initialization supports non-textured mini_icons.
    -- Generate centered rectangle configs for that exact draw path, not a
    -- separate panel whose lifetime/layer depends on a monkey-patched init.
    function HenchmenU37.crew_art_mini_icons(id, width, height)
        if not masks[id] or type(width) ~= "number" or type(height) ~= "number"
            or width <= 10 or height <= 10 then return nil end
        local scale = screen_scale()
        local real_size = max(1, round(min(width, height) * 0.75 * scale))
        local dimension = min(MAX_SIZE, real_size)
        local virtual_size = real_size / scale
        local left, top = (width - virtual_size) / 2 - 5, (height - virtual_size) / 2 - 5
        local boundaries = {}
        for i = 0, dimension do
            boundaries[i] = round(i * real_size / dimension) / scale
        end
        local result = {}
        for _, r in ipairs(rectangles_for(id, dimension)) do
            local x, y = boundaries[r[1]], boundaries[r[2]]
            local w, h = boundaries[r[1] + r[3]] - x, boundaries[r[2] + r[4]] - y
            if w > 0 and h > 0 then
                result[#result + 1] = {
                    left = left + x, top = top + y, w = w, h = h,
                    alpha = r[5] / LEVELS, color = Color.white,
                    layer = 1, blend_mode = "add"
                }
            end
        end
        return #result > 0 and result or nil
    end

    function HenchmenU37.create_crew_art(parent, id, size, layer)
        if not masks[id] or not parent or type(size) ~= "number" or size <= 0 then return nil end
        local icon
        local ok, err = pcall(function()
            local scale, offset_x, offset_y = screen_scale()
            local real_size = max(1, round(size * scale))
            local dimension = min(MAX_SIZE, real_size)
            local virtual_size = real_size / scale
            local rects = rectangles_for(id, dimension)
            icon = parent:panel({name = "hu37_crew_art", w = virtual_size, h = virtual_size, layer = layer or 1})
            icon:set_center(parent:w() / 2, parent:h() / 2)
            -- Optional world snap: a build without the world-position API
            -- can still display the correctly filtered, shared-edge geometry.
            pcall(function()
                if icon.world_x and icon.world_y and icon.set_world_position then
                    local x = (round(icon:world_x() * scale + offset_x) - offset_x) / scale
                    local y = (round(icon:world_y() * scale + offset_y) - offset_y) / scale
                    icon:set_world_position(x, y)
                end
            end)
            local boundaries = {}
            for i = 0, dimension do
                boundaries[i] = round(i * real_size / dimension) / scale
            end
            for _, r in ipairs(rects) do
                local x, y = boundaries[r[1]], boundaries[r[2]]
                local w, h = boundaries[r[1] + r[3]] - x, boundaries[r[2] + r[4]] - y
                if w > 0 and h > 0 then
                    icon:rect({
                        x = x, y = y, w = w, h = h,
                        color = Color.white, alpha = r[5] / LEVELS,
                        blend_mode = "normal"
                    })
                end
            end
        end)
        if ok then return icon end
        if icon then pcall(function() parent:remove(icon) end) end
        if Application and Application.error then
            Application:error("[HenchmenU37] Crew art render failed", tostring(id), tostring(err))
        end
        return nil
    end
end
-- Classic SuperBLT's global dofile discards all results. Publish the entry
-- point through the shared mod table as well as returning it for plain Lua.
HenchmenU37 = HenchmenU37 or {}
HenchmenU37._install_crew_art = install
return install
