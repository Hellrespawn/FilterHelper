local originals = {}
local GLOBALS = { "script", "defines", "storage", "game", "prototypes", "table_size" }
local original_util = package.preload["util"]
package.preload["util"] = function() return {} end
local handlers = require("src.handlers")
local items = require("src.items")
local constants = require("src.constants")
local original_add_items = items.add_items
local original_compare = table.compare
local original_deepcopy = table.deepcopy

describe("background GUI polling", function()
    local scheduled_interval, scheduled_handler, events
    local filter, redraws, player_state

    before_each(function()
        for _, name in ipairs(GLOBALS) do originals[name] = _G[name] end
        scheduled_interval, scheduled_handler = nil, nil
        events = {}
        _G.defines = {
            events = {
                on_player_created = "created", on_pre_player_removed = "removed",
                on_gui_opened = "opened", on_gui_closed = "closed",
                on_gui_click = "click", on_tick = "tick",
            },
            mouse_button_type = { left = 1, right = 2 },
            inventory = {},
        }
        _G.script = {
            on_init = function() end,
            on_configuration_changed = function() end,
            on_event = function(event, handler) events[event] = handler end,
            on_nth_tick = function(interval, handler)
                scheduled_interval, scheduled_handler = interval, handler
            end,
        }
        filter, redraws = nil, 0
        local player = { index = 1, valid = true }
        local entity = {
            valid = true, type = "pump", filter_slot_count = 0,
            get_output_inventory = function() end,
            get_inventory = function() end,
            get_fluid_filter = function() return filter end,
            set_fluid_filter = function(_, value) filter = value end,
        }
        player_state = {
            player = player, entity = entity, items = {}, active_items = {},
            elements = {
                main_frame = { valid = true },
                button_table = {
                    clear = function() redraws = redraws + 1 end,
                    add = function() return {} end,
                },
            },
        }
        _G.storage = { players = { player_state } }
        _G.game = { players = { player } }
        _G.prototypes = {
            quality = { normal = { name = "normal" } },
            item = {}, fluid = { water = { localised_name = "Water" } },
        }
        _G.table_size = function(value)
            local count = 0
            for _ in pairs(value) do count = count + 1 end
            return count
        end
        table.compare = function(a, b)
            for key in pairs(a) do if not b[key] then return false end end
            for key in pairs(b) do if not a[key] then return false end end
            return true
        end
        table.deepcopy = function(value)
            local copy = {}
            for key, item in pairs(value) do copy[key] = item end
            return copy
        end
    end)

    after_each(function()
        for _, name in ipairs(GLOBALS) do _G[name] = originals[name] end
        items.add_items = original_add_items
        table.compare = original_compare
        table.deepcopy = original_deepcopy
    end)

    it("registers a refresh every 60 ticks without a per-tick handler", function()
        dofile("control.lua")
        assert.equals(60, scheduled_interval)
        assert.is_function(scheduled_handler)
        assert.is_nil(events.tick)
    end)

    it("discovers suggestions on every scheduled invocation", function()
        local scans = 0
        items.add_items = function(_, suggestions)
            scans = scans + 1
            suggestions["water|normal"] = { name = "water", quality = "normal" }
        end
        dofile("control.lua")
        assert.is_function(scheduled_handler)
        scheduled_handler({ tick = 61 })
        assert.equals(1, scans)
        assert.equals(1, redraws)
    end)

    it("redraws immediately after a filter click without waiting for polling", function()
        player_state.items["water|normal"] = { name = "water", quality = "normal" }
        dofile("control.lua")
        events.click({
            player_index = 1, button = defines.mouse_button_type.left,
            element = { valid = true, tags = {
                mod = constants.MOD_TAG, action = constants.ACTION_SELECT,
                item = { name = "water", quality = "normal" },
            } },
        })
        assert.equals("water", filter)
        assert.equals(1, redraws)
        assert.same({ name = "water", quality = "normal" }, player_state.active_items["water|normal"])
    end)
end)

teardown(function() package.preload["util"] = original_util end)
