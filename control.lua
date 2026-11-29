local constants = require("src.constants")
local handlers = require("src.handlers")
local state = require("src.state")

script.on_init(state.init_storage)
script.on_configuration_changed(state.init_storage)

script.on_event(defines.events.on_player_created, handlers.on_player_created)
script.on_event(defines.events.on_pre_player_removed, handlers.on_pre_player_removed)
script.on_event(defines.events.on_gui_opened, handlers.on_gui_opened)
script.on_event(defines.events.on_gui_closed, handlers.on_gui_closed)
local CLICK_HANDLERS = {
    [constants.ACTION_SELECT] = handlers.on_gui_click,
    [constants.ACTION_DESELECT] = handlers.on_gui_click,
}

script.on_event(defines.events.on_gui_click, function(event)
    if event.element and event.element.valid and event.element.tags.mod == constants.MOD_TAG then
        local handler = CLICK_HANDLERS[event.element.tags.action]
        if handler then handler(event) end
    end
end)
script.on_event(defines.events.on_tick, handlers.on_tick)
