local constants = require("src.constants")
local fh_util = require("src.fh_util")
local M = {}

---@param hook_name string
---@param entity LuaEntity
---@param items table<string, ItemWithQuality>
---@return boolean
---Calls a remote hook on a target entity if needed. Returns true if the hook was used.
local function call_items_hook(hook_name, entity, items)
    local hook = prototypes.mod_data[constants.HOOKS_NAME].data[hook_name][fh_util.get_effective_name(entity)]
    if not hook then
        return false
    end
    for _, item in pairs(remote.call(hook[1], hook[2], entity)) do
        fh_util.add_item_to_table(items, item)
    end
    return true
end

local function contains(table, val)
    for i = 1, #table do
        if table[i] == val then
            return true
        end
    end
    return false
end

local function add_inventory_items(table, inventory)
    if inventory then
        for _, item in pairs(inventory.get_contents()) do
            fh_util.add_item_to_table(table, item)
        end
    end
end

local function get_items_by_fuel_category(fuel_category)
    if not settings.global[constants.SETTING_ADD_FUEL_ITEMS].value then
        return {}
    end
    if not storage.fuel_category_to_items_cache then
        storage.fuel_category_to_items_cache = {}
        for _, item_prototype in pairs(prototypes.item) do
            for _, item_fuel_category in pairs(item_prototype.fuel_categories or {}) do
                if not storage.fuel_category_to_items_cache[item_fuel_category] then
                    storage.fuel_category_to_items_cache[item_fuel_category] = {}
                end
                table.insert(storage.fuel_category_to_items_cache[item_fuel_category], item_prototype)
            end
        end
    end
    return storage.fuel_category_to_items_cache[fuel_category] or {}
end

function M.spoil_closure(items, exclude_inputs)
    local result = exclude_inputs and {} or table.deepcopy(items)
    while next(items) do
        local new_items = {}
        for _, item in pairs(items) do
            local item_prototype = prototypes.item[item.name]
            local spoil_result = item_prototype and item_prototype.spoil_result
            if spoil_result and not result[fh_util.make_item_id(spoil_result.name, item.quality)] then
                fh_util.add_item_to_table(new_items, spoil_result, item.quality)
                fh_util.add_item_to_table(result, spoil_result, item.quality)
            end
        end
        items = new_items
    end
    return result
end


function M.add_items_belt_inventory(entity, items)
    if entity.type == "entity-ghost" then
        return
    end
    for i = 1, entity.get_max_transport_line_index() do
        for _, item in pairs(entity.get_transport_line(i).get_contents()) do
            fh_util.add_item_to_table(items, item)
        end
    end
end

---@param entity LuaEntity
---@param items table<string, ItemWithQuality>
---@param upstream uint?
---@param downstream uint?
---Adds to the filter item list for a transport belt
function M.add_items_belt(entity, items, upstream, downstream)
    --TODO user config for this
    upstream = upstream or 10 -- number of belts upstream (inputs) of this belt to check for filter items
    downstream = downstream or 10 -- number of belts downstream (outputs) of this belt to check for filter items

    local effective_type = fh_util.get_effective_type(entity)
    if contains({ "transport-belt", "splitter", "lane-splitter", "underground-belt", "loader", "loader-1x1" }, effective_type) then
        M.add_items_belt_inventory(entity, items)
        if upstream > 0 then
            for _, belt in pairs(entity.belt_neighbours.inputs) do
                M.add_items_belt(belt, items, upstream - 1, 0)
            end
        end
        if downstream > 0 then
            for _, belt in pairs(entity.belt_neighbours.outputs) do
                M.add_items_belt(belt, items, 0, downstream - 1)
            end
        end
    end
    if effective_type == "underground-belt" then
        M.add_items_belt_inventory(entity, items)
        if upstream > 0 and entity.belt_to_ground_type == "output" and entity.underground_belt_neighbour then
            M.add_items_belt(entity.underground_belt_neighbour, items, upstream - 1, 0)
        end
        if downstream > 0 and entity.belt_to_ground_type == "input" and entity.underground_belt_neighbour then
            M.add_items_belt(entity.underground_belt_neighbour, items, 0, downstream - 1)
        end
    end
end

local function crafter_has_quality(entity)
    if entity.effects and entity.effects.quality and entity.effects.quality > 0 then
        return true
    end
    local proxy = entity
    if entity.type ~= "entity-ghost" then
        proxy = entity.surface.find_entity("item-request-proxy", entity.position)
        if not proxy or proxy.proxy_target ~= entity then
            return false
        end
    end
    for _, request in pairs(proxy.item_requests) do
        local module = prototypes.item[request.name]
        if module and module.type == "module" then
            local effects = module.module_effects
            if effects and effects.quality and effects.quality > 0 then
                return true
            end
        end
    end
    return false
end

---@param target LuaEntity
---@param items table<string, ItemWithQuality>
---Adds to the filter item list based on an entity being taken from
function M.add_items_pickup_target_entity(target, items)
    if call_items_hook("pickup_target", target, items) then
        return
    end

    local inventory = target.get_output_inventory()
    if target.type == "proxy-container" and target.proxy_target_entity then
        inventory = target.proxy_target_entity.get_inventory(target.proxy_target_inventory)
    end
    if target.type == "cargo-bay" and prototypes.entity[target.name].allow_unloading and target.cargo_bay_connection_owner then
        inventory = target.cargo_bay_connection_owner.get_output_inventory()
    end
    add_inventory_items(items, inventory)
    M.add_items_assembling_machine_output(target, items)
    M.add_items_fuel_entity_output(target, items)
    M.add_items_transport_belt_connectable(target, items)
end

---@param entity LuaEntity
---@param items table<string, ItemWithQuality>
---Adds to the filter item list based on an assembling machine being taken from
function M.add_items_assembling_machine_output(target, items)
    if fh_util.get_effective_type(target) == "assembling-machine" then
        local recipe, quality = target.get_recipe()
        if not recipe then
            return
        end

        -- Add spoiled ingredients as outputs
        for _, ingredient in pairs(recipe.ingredients) do
            if ingredient.type == "item" then
                fh_util.add_item_to_table(items, prototypes.item[ingredient.name].spoil_result, quality)
            end
        end

        -- Add quality outputs
        local has_quality = crafter_has_quality(target)
        local skip_locked_qualities = settings.global[constants.SETTING_UNLOCKED_QUALITIES_ONLY].value
        while quality do
            for _, product in pairs(recipe.products) do
                if product.type == "item" then
                    fh_util.add_item_to_table(items, product, quality)
                end
            end
            if not has_quality then
                break
            end
            quality = quality.next
            if quality and skip_locked_qualities and not target.force.is_quality_unlocked(quality) then
                break
            end
        end
    end
end

---@param entity LuaEntity
---@param items table<string, ItemWithQuality>
---Adds to the filter item list based on the fuel the entity burns
function M.add_items_fuel_entity_input(entity, items)
    if not (entity.burner and entity.burner.valid) then
        return
    end

    for fuel_category, _ in pairs(entity.burner.fuel_categories) do
        for _, item_prototype in pairs(get_items_by_fuel_category(fuel_category)) do
            fh_util.add_item_to_table(items, item_prototype)
        end
    end
end

---@param entity LuaEntity
---@param items table<string, ItemWithQuality>
---Adds to the filter item list based on the fuel the entity burns, burnt/spoiler result
function M.add_items_fuel_entity_output(entity, items)
    if not (entity.burner and entity.burner.valid) then
        return
    end

    for fuel_category, _ in pairs(entity.burner.fuel_categories) do
        for _, item_prototype in pairs(get_items_by_fuel_category(fuel_category)) do
            fh_util.add_item_to_table(items, item_prototype.burnt_result)
            fh_util.add_item_to_table(items, item_prototype.spoil_result)
        end
    end
end

---@param target LuaEntity
---@param items table<string, ItemWithQuality>
---Adds to the filter item list based on an entity being given to
function M.add_items_drop_target_entity(target, items)
    if call_items_hook("drop_target", target, items) then
        return
    end

    if contains({ "assembling-machine", "rocket-silo" }, fh_util.get_effective_type(target)) then
        local recipe, quality = target.get_recipe()
        if recipe then
            for _, ingredient in pairs(recipe.ingredients) do
                if ingredient.type == "item" then
                    fh_util.add_item_to_table(items, ingredient, quality)
                end
            end
        end
    end
    M.add_items_fuel_entity_input(target, items)
    M.add_items_transport_belt_connectable(target, items)
end

---@param entity LuaEntity
---@param items table<string, ItemWithQuality>
---@param ignore_slots boolean?
---Adds to the filter item list for an inserter
function M.add_items_inserter(entity, items, ignore_slots, ignored_entity)
    if fh_util.get_effective_type(entity) == "inserter" and (ignore_slots or entity.filter_slot_count > 0) then
        for _, target in pairs(entity.surface.find_entities_filtered { position = entity.pickup_position }) do
            if target ~= ignored_entity and not target.prototype.has_flag("no-automated-item-removal") then
                M.add_items_pickup_target_entity(target, items)
            end
        end
        for _, target in pairs(entity.surface.find_entities_filtered { position = entity.drop_position }) do
            if target ~= ignored_entity and not target.prototype.has_flag("no-automated-item-insertion") then
                M.add_items_drop_target_entity(target, items)
            end
        end
    end
end

---@param entity LuaEntity
---@param items table<string, ItemWithQuality>
---Adds to the filter item list based on the connected transport belts
function M.add_items_transport_belt_connectable(entity, items)
    M.add_items_belt(entity, items, nil, nil)
end

---@param entity LuaEntity
---@param items table<string, ItemWithQuality>
---Adds to the filter item list for a splitter
function M.add_items_splitter(entity, items)
    if not contains({ "splitter", "lane-splitter" }, fh_util.get_effective_type(entity)) then
        return
    end

    for _, always_shown_item in pairs(util.split(settings.global[constants.SETTING_SPLITTER_ITEMS].value, ",")) do
        if always_shown_item and always_shown_item ~= "" then
            if prototypes.item[always_shown_item] then
                fh_util.add_item_to_table(items, always_shown_item)
            else
                game.print({ "fh.unknown-default-item", always_shown_item })
            end
        end
    end

    M.add_items_transport_belt_connectable(entity, items)
end

---@param entity LuaEntity
---@param items table<string, ItemWithQuality>
---Adds to the filter item list for a loader
function M.add_items_loader(entity, items)
    if not contains({ "loader", "loader-1x1" }, fh_util.get_effective_type(entity)) then
        return
    end

    M.add_items_transport_belt_connectable(entity, items)

     if entity.type ~= "entity-ghost" and entity.loader_container and entity.loader_container.valid then
        if entity.loader_type == "input" then
            M.add_items_drop_target_entity(entity.loader_container, items)
        elseif entity.loader_type == "output" then
            M.add_items_pickup_target_entity(entity.loader_container, items)
        end
    end
end

---@param entity LuaEntity
---@param items table <string, ItemWithQuality>
---Adds to the filter item list based on the connected circuit signals
function M.add_items_circuit(entity, items)
    if entity.get_control_behavior() then
        local control = entity.get_control_behavior()
        if control and (
            control.type == defines.control_behavior.type.generic_on_off
                or control.type == defines.control_behavior.type.inserter
        ) then
            local signals = entity.get_signals(defines.wire_connector_id.circuit_red, defines.wire_connector_id.circuit_green)
            if signals then
                for _, signal in pairs(signals) do
                    local signal_id = signal.signal
                    if signal_id.name and (signal_id.type == "item" or not signal_id.type) then
                        fh_util.add_item_to_table(items, signal_id)
                    end
                end
            end
        end
    end
end

local function inserter_connects_to(inserter, entity, endpoint, blocked_flag)
    local target = inserter[endpoint .. "_target"]
    if target then
        return target == entity
    end
    -- Frozen entities may have no live target. Use the same positional
    -- discovery as add_items_inserter, without depending on Space Age.
    if entity.prototype.has_flag(blocked_flag) then
        return false
    end
    for _, candidate in pairs(inserter.surface.find_entities_filtered {
        position = inserter[endpoint .. "_position"],
    }) do
        if candidate == entity then
            return true
        end
    end
    return false
end

---@param entity LuaEntity
---@param items table <string, ItemWithQuality>
function M.add_items_chest(entity, items)
    if contains({ "container", "logistic-container" }, fh_util.get_effective_type(entity)) then
        -- contents
        add_inventory_items(items, entity.get_output_inventory())

        -- relevant inserters
        local bb = entity.bounding_box
        local distance = 3
        local area = { { bb.left_top.x - distance, bb.left_top.y - distance }, { bb.right_bottom.x + distance, bb.right_bottom.y + distance } }

        for _, inserter in pairs(entity.surface.find_entities_filtered { type = "inserter", area = area }) do
            if inserter_connects_to(inserter, entity, "pickup", "no-automated-item-removal")
                or inserter_connects_to(inserter, entity, "drop", "no-automated-item-insertion") then
                M.add_items_inserter(inserter, items, true, entity)
            end
        end
    end
end

---@param entity LuaEntity
---@param items table <string, ItemWithQuality>
function M.add_items_vehicle(entity, items)
    -- contents
    if contains({ "car", "cargo-wagon", "spider-vehicle" }, fh_util.get_effective_type(entity)) then
        for _, inventory_type in pairs { defines.inventory.car_trunk, defines.inventory.cargo_wagon, defines.inventory.spider_trunk } do
            local inventory = entity.get_inventory(inventory_type)
            if inventory then
                add_inventory_items(items, inventory)
                return
            end
        end
    end
end

---@param entity LuaEntity
---@param items table <string, ItemWithQuality>
function M.add_items_miner(entity, items)
    -- contents
    if fh_util.get_effective_type(entity) == "mining-drill" then
        local radius = fh_util.get_effective_prototype(entity).mining_drill_radius
        for _, resource in pairs(entity.surface.find_entities_filtered {
            area = { { entity.position.x - radius, entity.position.y - radius }, { entity.position.x + radius, entity.position.y + radius } },
            type = "resource",
        }) do
            fh_util.add_item_to_table(items, resource)
        end
    end
end

---@param entity LuaEntity
---@param items table <string, ItemWithQuality>
function M.add_items_pump(entity, items)
    -- contents
    if fh_util.get_effective_type(entity) == "pump" then
        if entity.type ~= "entity-ghost" then
            local fluid = entity.get_fluid(1)
            if fluid then
                fh_util.add_item_to_table(items, fluid)
            end
        end
        for _, connection in pairs(entity.get_fluid_box_pipe_connections(1)) do
            if connection.target then
                local fluid_filter = connection.target.get_fluid_filter(connection.target_fluidbox_index)
                if fluid_filter then
                    fh_util.add_item_to_table(items, fluid_filter)
                end
                for fluid in pairs(connection.target.get_fluid_contents()) do
                    fh_util.add_item_to_table(items, fluid)
                end
            end
        end
    end
end


---@param entity LuaEntity
---@param items table<string, ItemWithQuality>
---@return table<string, ItemWithQuality>
---Adds to the filter item list for the given entity
function M.add_items(entity, items)
    M.add_items_inserter(entity, items)
    M.add_items_splitter(entity, items)
    M.add_items_loader(entity, items)
    --TODO have a second column for signals
    M.add_items_circuit(entity, items)
    M.add_items_chest(entity, items)
    M.add_items_vehicle(entity, items)
    M.add_items_miner(entity, items)
    M.add_items_pump(entity, items)
    return items
end


return M
