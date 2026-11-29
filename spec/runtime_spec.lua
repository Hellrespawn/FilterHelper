local original_prototypes = _G.prototypes
local original_game = _G.game
local original_storage = _G.storage
local original_deepcopy = table.deepcopy
local original_util = package.preload["util"]

after_each(function()
    _G.prototypes = original_prototypes
    _G.game = original_game
    _G.storage = original_storage
    table.deepcopy = original_deepcopy
end)

teardown(function()
    package.preload["util"] = original_util
end)

-- Factorio's util module is unavailable outside the game.
package.preload["util"] = function() return {} end
local fh_util = require("src.fh_util")
local items = require("src.items")
local state = require("src.state")

describe("item suggestions", function()
    before_each(function()
        _G.prototypes = { quality = { normal = { name = "normal" } }, item = {} }
        table.deepcopy = function(value)
            local result = {}
            for key, item in pairs(value) do result[key] = item end
            return result
        end
    end)

    it("normalizes a prototype and an explicit quality", function()
        assert.same({ name = "iron-plate", quality = "rare" },
            fh_util.canonize_item({ name = "iron-plate", object_name = "LuaItemPrototype" }, "rare"))
    end)

    it("deduplicates identical items while preserving distinct qualities", function()
        local suggestions = {}
        fh_util.add_item_to_table(suggestions, "iron-plate")
        fh_util.add_item_to_table(suggestions, { name = "iron-plate", quality = "normal" })
        fh_util.add_item_to_table(suggestions, "iron-plate", "rare")
        assert.same({
            ["iron-plate|normal"] = { name = "iron-plate", quality = "normal" },
            ["iron-plate|rare"] = { name = "iron-plate", quality = "rare" },
        }, suggestions)
    end)

    it("follows cyclic spoilage without looping and preserves quality", function()
        prototypes.item.fresh = { spoil_result = { name = "spoiled" } }
        prototypes.item.spoiled = { spoil_result = { name = "fresh" } }
        local original = { ["fresh|rare"] = { name = "fresh", quality = "rare" } }
        local result = items.spoil_closure(original)
        assert.same({ name = "spoiled", quality = "rare" }, result["spoiled|rare"])
        assert.same({ ["fresh|rare"] = { name = "fresh", quality = "rare" } }, original)
    end)
end)

describe("storage lifecycle", function()
    it("rebuilds player state and invalidates fuel data after configuration changes", function()
        local destroyed = false
        local player = { index = 1, valid = true }
        _G.game = { players = { player } }
        _G.storage = {
            fuel_category_to_items_cache = { stale = {} },
            players = { { elements = { main_frame = {
                valid = true, destroy = function() destroyed = true end,
            } } } },
        }
        state.init_storage()
        assert.is_true(destroyed)
        assert.is_nil(storage.fuel_category_to_items_cache)
        assert.same({}, storage.players[1].items)
        assert.equals(player, state.get_player(1).player)
    end)
end)

describe("GUI event ownership", function()
    it("ignores another mod's click before accessing its entity", function()
        local player = { index = 1, valid = true }
        _G.storage = { players = { { player = player } } }
        local handlers = require("src.handlers")
        handlers.on_gui_click({ player_index = 1, element = { valid = true, tags = { mod = "other-mod" } } })
    end)
end)
