local constants = require("src.constants")

data:extend {
    {
        type = "bool-setting",
        name = constants.SETTING_ENABLE_INSERTER_FILTERS,
        setting_type = "runtime-global",
        default_value = true,
        order = "a",
    },
    {
        type = "string-setting",
        name = constants.SETTING_SPLITTER_ITEMS,
        allow_blank = true,
        auto_trim = true,
        setting_type = "runtime-global",
        default_value = "deconstruction-planner,no-item",
        order = "b",
    },
    {
        type = "bool-setting",
        name = constants.SETTING_ADD_FUEL_ITEMS,
        setting_type = "runtime-global",
        default_value = true,
        order = "c",
    },
    {
        type = "bool-setting",
        name = constants.SETTING_UNLOCKED_QUALITIES_ONLY,
        setting_type = "runtime-global",
        default_value = false,
        order = "d",
    },
}
