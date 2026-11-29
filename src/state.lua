local M = {}

function M.get_player(player_index)
    local player_global = storage.players[player_index]
    if player_global and player_global.player and player_global.player.valid then
        return player_global
    end
end

---@param player LuaPlayer
function M.init_player(player)
    ---@class PlayerTable
    storage.players[player.index] = {
        player = player,
        elements = {},
        items = {}, ---@type table<string, ItemWithQuality>
        active_items = {}, ---@type table<string, ItemWithQuality>
        entity = nil, ---@type LuaEntity?
    }
end

function M.init_storage()
    storage.players = storage.players or {}
    storage.fuel_category_to_items_cache = nil
    for _, player in pairs(game.players) do
        local previous = storage.players[player.index]
        if previous and previous.elements and previous.elements.main_frame and previous.elements.main_frame.valid then
            previous.elements.main_frame.destroy()
        end
        M.init_player(player)
    end
end

return M
