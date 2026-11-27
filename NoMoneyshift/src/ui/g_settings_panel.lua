-- app/NoMoneyshift/src/ui/g_settings_panel.lua
-- Presentation module: contents of the g-force window's settings (title bar
-- button). Writes straight into the persisted settings table.

local SettingsControls = require("src.ui.settings_controls")

local slider = SettingsControls.slider

local GSettingsPanel = {}

local MIN_FLOOR_G = 0.5
local MAX_FLOOR_G = 4.0

--- Draws the g-force settings controls.
-- @param settings table From Settings.load
function GSettingsPanel.draw(settings)
    slider(settings, "Default max g (graph scale)", "##gForceFloor", "gForceFloorG",
        MIN_FLOOR_G, MAX_FLOOR_G, "%.1f g", 0.1)
    ui.textWrapped("The graph's outer ring starts at this value and grows in 0.5 g steps "
        .. "once a record goes past it. Reset returns it here.")
end

return GSettingsPanel
