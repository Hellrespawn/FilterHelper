local constants = require("src.constants")

local styles = data.raw["gui-style"].default

styles[constants.STYLE_SCROLL_PANE] = {
    type = "scroll_pane_style",
    parent = "naked_scroll_pane",
    vertical_flow_style = {
        type = "vertical_flow_style",
        vertically_stretchable = "on",
        horizontally_stretchable = "on",
    },
    background_graphical_set = deep_slot_background_tiling(40, 40),
}

-- In order to override the logic for an entity just add their name pointing to a remote interface in your own mod:
-- data.raw["mod-data"][constants.HOOKS_NAME].data.drop_target["assembling-machine-3"] = {"my_mod", "my_function"}
data:extend {
    {
        type = "mod-data",
        name = constants.HOOKS_NAME,
        data = { drop_target = {}, pickup_target = {} },
    },
}
-- In your remote interface you will receive the entity. An array of items should be returned.
-- Items are allowed to be in several formats. See fh_util for details. Some examples are:
-- * Item name
-- * Item runtime prototype
-- * { name = <item name> }
-- * { name = <item name>, quality = <quality or quality name> }
-- Note: your mod becomes responsible for ALL suggestions for that entity, like burn results and spoilage.
