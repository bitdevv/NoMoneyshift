-- app/NoMoneyshift/src/ui/steer_settings_panel.lua
-- Presentation module: contents of the steering / FFB window's settings
-- (title bar button). Writes straight into the persisted settings table.

local SettingsControls = require("src.ui.settings_controls")

local slider = SettingsControls.slider
local toggle = SettingsControls.toggle

local SteerSettingsPanel = {}

local MIN_SECONDS = 2
local MAX_SECONDS = 20

--- Draws the steering / FFB settings controls.
-- @param settings table From Settings.load
function SteerSettingsPanel.draw(settings)
    slider(settings, "History length", "##steerTraceSeconds", "steerTraceSeconds",
        MIN_SECONDS, MAX_SECONDS, "%.0f s", 1)
    ui.textWrapped("Changing the length clears the graph.")
    toggle(settings, "Show steering (blue line and wheel dial)", "steerShowSteering")
    toggle(settings, "Show force feedback (yellow line and bar)", "steerShowFfb")
    ui.separator()
    ui.textWrapped("Steering is drawn as a share of the car's full steering lock, "
        .. "above the centre line = turning right.")
    ui.textWrapped("Force feedback is AC's final output as a share of full scale. "
        .. "Red: clipping (output saturated), so detail is lost; lower the FFB gain.")
end

return SteerSettingsPanel
