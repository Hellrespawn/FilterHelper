local constants = require("src.constants")
local get_filter_updater = require("src.filter_updaters").get_updater
local fh_util = require("src.fh_util")
local gui = require("src.gui")
local items = require("src.items")
local state = require("src.state")
local M = {}
local CLICK_ACTIONS = { [constants.ACTION_SELECT] = true, [constants.ACTION_DESELECT] = true }

local function update_ui(player_global, check_items)
    if not player_global.entity or not player_global.entity.valid then
        return
    end
    local updater = get_filter_updater(player_global.entity)
    if not updater then
        return
    end

    local interface_open = player_global.elements.main_frame and player_global.elements.main_frame.valid
    local update_interface = false

    if check_items or interface_open then
        local old_active_items = player_global.active_items
        player_global.active_items = updater.get_active_items()
        for item_id, item in pairs(player_global.active_items) do
            player_global.items[item_id] = item
        end
        if not table.compare(player_global.active_items, old_active_items) then
            update_interface = true
        end
    end
    if check_items then
        local old_item_count = table_size(player_global.items)
        items.add_items(player_global.entity, player_global.items)
        if table_size(player_global.items) > old_item_count then
            update_interface = true
        end
    end
    if not interface_open and (next(player_global.items) or next(player_global.active_items)) then
        update_interface = true
    end

    if update_interface then
        if not interface_open then
            gui.create_gui(player_global)
        end
        gui.update_gui(player_global, updater)
    end
end

function M.on_player_created(event)
    state.init_player(game.get_player(event.player_index))
end

function M.on_pre_player_removed(event)
    storage.players[event.player_index] = nil
end

-- EVENT on_gui_opened
function M.on_gui_opened(event)
    -- the entity that is opened
    local player_global = state.get_player(event.player_index)
    if player_global and event.entity and fh_util.get_effective_type(event.entity) ~= "proxy-container" then
        player_global.entity = event.entity
        update_ui(player_global, true)
    end
end

--EVENT on_gui_closed
function M.on_gui_closed(event)
    local player_global = state.get_player(event.player_index)
    if not player_global then return end
    if player_global.elements.main_frame and player_global.elements.main_frame.valid then
        player_global.elements.main_frame.destroy()
    end
    player_global.entity = nil
    player_global.items = {}
    player_global.active_items = {}
end

--EVENT on_gui_click
function M.on_gui_click(event)
    local player_global = state.get_player(event.player_index)
    if not player_global then
        return
    end

    if not event.element or not event.element.valid or event.element.tags.mod ~= constants.MOD_TAG then
        return
    end
    local entity = player_global.entity
    local clicked_item = event.element.tags.item
    local action = event.element.tags.action

    if entity and entity.valid and CLICK_ACTIONS[action] then
        local updater = get_filter_updater(entity)
        if not updater then
            return
        end
        local command
        if event.button == defines.mouse_button_type.left then
            command = updater.add
        elseif event.button == defines.mouse_button_type.right then
            command = updater.remove
        end

        if not command then return end
        local fail_message = command(clicked_item, { alt = event.alt, control = event.control, shift = event.shift })
        if fail_message then
            -- Play fail sound if filter slots are full or empty
            entity.surface.play_sound { path = "utility/cannot_build", volume_modifier = 1.0 }
            player_global.player.create_local_flying_text { text = fail_message, create_at_cursor = true }
        end
        update_ui(player_global)
    end
end

function M.on_tick(event)
    for _, player in pairs(game.players) do
        local player_global = state.get_player(player.index)
        if player_global then
            update_ui(player_global, event.tick % 60 == 0)
        end
    end
end


return M
