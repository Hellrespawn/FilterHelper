local original_util = package.preload["util"]
package.preload["util"] = function() return {} end
local items = require("src.items")

teardown(function() package.preload["util"] = original_util end)

describe("chest inserter connections", function()
    local original_prototypes = _G.prototypes

    before_each(function()
        _G.prototypes = {
            quality = { normal = { name = "normal" } },
            mod_data = { fh_items_hooks = { data = { pickup_target = {}, drop_target = {} } } },
        }
        local constants = require("src.constants")
        prototypes.mod_data[constants.HOOKS_NAME] = prototypes.mod_data.fh_items_hooks
    end)

    after_each(function() _G.prototypes = original_prototypes end)

    local function suggestions_for(connection, live_target, nearby)
        local chest = {
            type = "container", name = "chest",
            bounding_box = { left_top = { x = 0, y = 0 }, right_bottom = { x = 1, y = 1 } },
            prototype = { has_flag = function() return false end },
            get_output_inventory = function() return nil end,
        }
        local source = {
            type = connection == "pickup" and "assembling-machine" or "container", name = "source",
            get_recipe = function()
                return { ingredients = { { type = "item", name = "iron-plate" } } }, { name = "normal" }
            end,
            prototype = { has_flag = function() return false end },
            get_output_inventory = function()
                return { get_contents = function() return { { name = "iron-plate" } } end }
            end,
        }
        local pickup = { x = 0.5, y = -1.5 }
        local drop = { x = 0.5, y = 0.5 }
        if connection == "pickup" then pickup, drop = drop, pickup end
        local inserter = {
            type = "inserter", filter_slot_count = 0,
            pickup_position = pickup, drop_position = drop,
        }
        if live_target then inserter[connection .. "_target"] = live_target == "chest" and chest or source end
        local surface = {
            find_entities_filtered = function(filter)
                if filter.type then return { inserter } end
                if filter.position == (connection == "pickup" and pickup or drop) then
                    return nearby and {} or { chest }
                end
                return { source }
            end,
        }
        chest.surface, inserter.surface = surface, surface
        local suggestions = {}
        items.add_items_chest(chest, suggestions)
        return suggestions
    end

    it("finds source items behind an inserter with a missing drop target", function()
        assert.same({ name = "iron-plate", quality = "normal" }, suggestions_for("drop")["iron-plate|normal"])
    end)

    it("recognizes a missing pickup target without Space Age globals", function()
        assert.same({ name = "iron-plate", quality = "normal" }, suggestions_for("pickup")["iron-plate|normal"])
    end)

    it("does not connect an unrelated nearby inserter", function()
        assert.same({}, suggestions_for("drop", nil, true))
    end)

    it("preserves an explicit target even when another chest is at the position", function()
        assert.same({}, suggestions_for("drop", "other"))
    end)

    it("preserves existing live connections", function()
        assert.is_not_nil(suggestions_for("drop", "chest")["iron-plate|normal"])
    end)
end)
