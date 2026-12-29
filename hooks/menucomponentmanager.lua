-- Original CrewManagementGui bridge. The original class is loaded from the
-- modern game source only when Update 37.1 does not define it natively.
HenchmenU37 = HenchmenU37 or {}
-- BLT changes its global ModPath for every hook, including nested requires.
local mod_path = ModPath

-- A native implementation always wins. The port is loaded only when the
-- current game build does not provide CrewManagementGui.
if not CrewManagementGui then
    dofile(mod_path .. "hooks/crewmanagementgui.lua")
end

local _hu37_crew_gui_ported = CrewManagementGui and CrewManagementGui._hu37_ported == true
HenchmenU37._crew_management_gui_ported = _hu37_crew_gui_ported

if not _hu37_crew_gui_ported then
    return
end

-- Load the compatibility layer only when the user opens the Crew Management
-- screen. MenuComponentManager can be required before BlackMarketManager and
-- MenuSceneManager are defined, so loading adapters at file scope is too early.
local installed_for
local function _hu37_apply_crew_gui_compat()
    if installed_for and installed_for.market == BlackMarketManager
        and installed_for.gui == BlackMarketGui and installed_for.scene == MenuSceneManager
        and type(HenchmenU37.crew_blackmarket_boolean) == "function"
        and type(HenchmenU37.ensure_crew_scene_api) == "function" then
        return true
    end
    if type(BlackMarketManager) ~= "table" then
        Application:error("[HenchmenU37] BlackMarketManager is not initialized yet")
        return false
    end
    local ok, err = pcall(dofile, mod_path .. "hooks/crewmanagementgui_compat.lua")
    if not ok then
        Application:error("[HenchmenU37] Failed to load CrewManagementGui compatibility layer", err)
        return false
    end
    installed_for = {market = BlackMarketManager, gui = BlackMarketGui, scene = MenuSceneManager}
    return type(HenchmenU37.crew_blackmarket_boolean) == "function"
        and type(HenchmenU37.ensure_crew_scene_api) == "function"
end

local function _hu37_original(name)
    return MenuComponentManager[name]
end

if not MenuComponentManager.create_crew_management_gui then
    function MenuComponentManager:create_crew_management_gui(node)
        if not node or not CrewManagementGui then return end
        if self._crew_management_gui then return end

        if HenchmenU37.ensure_localization then HenchmenU37.ensure_localization() end
        if not HenchmenU37.ensure_crew_icons then
            local ok, err = pcall(dofile, mod_path .. "hooks/crew_icons.lua")
            if not ok then Application:error("[HenchmenU37] Crew icon helper failed", err) end
        end
        if HenchmenU37.ensure_crew_icons then
            HenchmenU37.ensure_crew_icons(mod_path)
        end

        -- At this point the game managers have been initialized. Apply the
        -- adapters before any CrewManagementGui method can call them.
        if not _hu37_apply_crew_gui_compat() then
            Application:error("[HenchmenU37] CrewManagementGui compatibility API is unavailable")
            return
        end

        if managers.menu_scene and HenchmenU37.ensure_crew_scene_api then
            local api_ok = HenchmenU37.ensure_crew_scene_api(managers.menu_scene)
            if not api_ok then
                Application:error("[HenchmenU37] Crew preview scene API is incomplete")
                return
            end
        end

        if HenchmenU37.ensure_crew_blackmarket_api then
            local api_ok = HenchmenU37.ensure_crew_blackmarket_api(managers and managers.blackmarket)
            if not api_ok then
                Application:error("[HenchmenU37] BlackMarketManager compatibility API is incomplete")
                return
            end
        end

        local scene = managers.menu_scene
        if scene and scene.enter_henchmen_preview then
            if scene._hu37_preview_active then
                -- Returning from an owned inventory must not respawn mannequins.
                if scene._current_scene_template ~= "crew_management" and scene.set_scene_template then
                    scene:set_scene_template("crew_management")
                end
                if scene.set_henchmen_visible then scene:set_henchmen_visible(true) end
            else
                scene:enter_henchmen_preview()
            end
        end

        local ok, gui = pcall(function()
            return CrewManagementGui:new(self._ws, self._fullscreen_ws, node)
        end)
        if ok and gui then
            self._crew_management_gui = gui
        else
            Application:error("[HenchmenU37] Failed to create CrewManagementGui", gui)
            if managers.menu_scene and managers.menu_scene.leave_henchmen_preview then
                managers.menu_scene:leave_henchmen_preview()
            end
        end
    end
end

if not MenuComponentManager.close_crew_management_gui then
    function MenuComponentManager:close_crew_management_gui()
        local had_gui = self._crew_management_gui ~= nil
        if self._crew_management_gui then
            local gui = self._crew_management_gui
            self._crew_management_gui = nil
            if gui.close then pcall(function() gui:close() end) end
        end
        local scene = managers.menu_scene
        if self._hu37_crew_inventory_active then
            if had_gui and scene and scene.set_henchmen_visible then scene:set_henchmen_visible(false) end
        elseif scene and scene._hu37_preview_active and scene.leave_henchmen_preview then
            scene:leave_henchmen_preview()
        end
    end
end

-- U37 closes every component not listed on the destination node, even if
-- it was not open. Track our own inventory destinations separately from
-- ordinary player inventory; leave the scene only on real navigation away.
local original_set_active = MenuComponentManager.set_active_components
if type(original_set_active) == "function" then
    function MenuComponentManager:set_active_components(components, node)
        local params = node and node:parameters() or {}
        local data = params.data
        local previous_inventory = self._hu37_crew_inventory_active
        local is_inventory = params.name == "blackmarket_node"
        self._hu37_crew_inventory_active = is_inventory and (self._hu37_crew_inventory_pending
            or (type(data) == "table" and data._hu37_crew_inventory)
            or previous_inventory) or false
        self._hu37_crew_inventory_pending = nil
        return original_set_active(self, components, node)
    end
end

-- The U37 component manager's shutdown predates Crew Management and does
-- not close it automatically (notably when starting a heist from inventory).
local original_close = MenuComponentManager.close
if type(original_close) == "function" then
    function MenuComponentManager:close(...)
        self._hu37_crew_inventory_active = false
        self._hu37_crew_inventory_pending = nil
        self:close_crew_management_gui()
        return original_close(self, ...)
    end
end

Hooks:PostHook(MenuComponentManager, "init", "HenchmenU37_RegisterCrewManagement", function(self)
    if self._active_components and not self._active_components.crew_management then
        self._active_components.crew_management = {
            create = callback(self, self, "create_crew_management_gui"),
            close = callback(self, self, "close_crew_management_gui")
        }
    end
end)

-- Defer rebuilding panels until the input handler has returned. A queued
-- refresh belongs to the current GUI only and expires on navigation.
Hooks:PostHook(MenuComponentManager, "update", "HenchmenU37_RefreshCrew", function(self)
    local gui = self._crew_management_gui
    if gui then gui._hu37_back_pending = nil end
    if gui and gui._hu37_refresh then
        local node = gui._node
        gui._hu37_refresh = nil
        -- Recreate only the card widgets; never close/enter the 3D scene.
        self._crew_management_gui = nil
        gui:close()
        local ok, refreshed = pcall(function()
            return CrewManagementGui:new(self._ws, self._fullscreen_ws, node)
        end)
        if ok and refreshed then
            self._crew_management_gui = refreshed
        else
            Application:error("[HenchmenU37] Failed to refresh crew cards", refreshed)
        end
    end
end)

local function _hu37_wrap_component_input(method_name, callback_name, pass_all)
    local original = _hu37_original(method_name)
    if type(original) ~= "function" or MenuComponentManager["_hu37_wrapped_" .. method_name] then return end
    MenuComponentManager["_hu37_wrapped_" .. method_name] = true
    MenuComponentManager[method_name] = function(self, ...)
        local gui = self._crew_management_gui
        if gui and type(gui[callback_name]) == "function" then
            if pass_all then
                local used, pointer = gui[callback_name](gui, ...)
                if used then return true, pointer end
            else
                gui[callback_name](gui, ...)
                return true
            end
        end
        return original(self, ...)
    end
end

-- U37 distinguishes true (exclusive text/input capture, blocks ESC) from
-- 1 (component has navigation focus, ESC allowed). Preserve that distinction
-- and give system dialogs first priority.
local original_focus = MenuComponentManager.input_focus
if type(original_focus) == "function" then
    function MenuComponentManager:input_focus(...)
        local focus = original_focus(self, ...)
        if focus == true then return true end
        local gui = self._crew_management_gui
        return gui and gui:input_focus() or focus
    end
end

local original_back = MenuComponentManager.back_pressed
if type(original_back) == "function" then
    function MenuComponentManager:back_pressed(...)
        local gui = self._crew_management_gui
        if gui then return gui:back_pressed() end
        return original_back(self, ...)
    end
end
_hu37_wrap_component_input("move_up", "move_up")
_hu37_wrap_component_input("move_down", "move_down")
_hu37_wrap_component_input("move_left", "move_left")
_hu37_wrap_component_input("move_right", "move_right")
_hu37_wrap_component_input("confirm_pressed", "confirm_pressed")
_hu37_wrap_component_input("special_btn_pressed", "special_btn_pressed", false)
_hu37_wrap_component_input("next_page", "next_page")
_hu37_wrap_component_input("previous_page", "previous_page")

local _hu37_old_mouse_pressed = MenuComponentManager.mouse_pressed
if _hu37_old_mouse_pressed and not MenuComponentManager._hu37_mouse_pressed_wrapped then
    MenuComponentManager._hu37_mouse_pressed_wrapped = true
    function MenuComponentManager:mouse_pressed(o, button, x, y)
        local gui = self._crew_management_gui
        if gui then
            if button == Idstring("mouse wheel up") then
                gui:mouse_wheel_up(x, y)
                return true
            elseif button == Idstring("mouse wheel down") then
                gui:mouse_wheel_down(x, y)
                return true
            end
            gui:mouse_pressed(button, x, y)
            return true
        end
        return _hu37_old_mouse_pressed(self, o, button, x, y)
    end
end

local _hu37_old_mouse_moved = MenuComponentManager.mouse_moved
if _hu37_old_mouse_moved and not MenuComponentManager._hu37_mouse_moved_wrapped then
    MenuComponentManager._hu37_mouse_moved_wrapped = true
    function MenuComponentManager:mouse_moved(o, x, y)
        local gui = self._crew_management_gui
        if gui then
            local used, pointer = gui:mouse_moved(o, x, y)
            return used, pointer or "arrow"
        end
        return _hu37_old_mouse_moved(self, o, x, y)
    end
end
