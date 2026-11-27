-- app/NoMoneyshift/src/ui/pedal_settings_panel.lua
-- Presentation module: contents of the pedal window's settings (title bar
-- button). Writes straight into the persisted settings table.

local SettingsControls = require("src.ui.settings_controls")

local slider = SettingsControls.slider
local toggle = SettingsControls.toggle

local PedalSettingsPanel = {}

local MIN_SECONDS = 2
local MAX_SECONDS = 20

--- Draws the pedal settings controls.
-- @param settings table From Settings.load
function PedalSettingsPanel.draw(settings)
    slider(settings, "History length", "##pedalTraceSeconds", "pedalTraceSeconds",
        MIN_SECONDS, MAX_SECONDS, "%.0f s", 1)
    ui.textWrapped("Changing the length clears the graph.")
    toggle(settings, "Show handbrake (white)", "pedalShowHandbrake")
    toggle(settings, "Show wheel lockups (pink FL, FR, RL, RR lanes)", "pedalShowLockups")
    ui.separator()
    ui.textWrapped("Amber: ABS acting (brake line, brake bar and ABS lane; the lane "
        .. "shows only when the car has ABS switched on).")
    ui.textWrapped("Pink: wheel locked, i.e. the tyre turns under 70 % of its road "
        .. "speed above 3 m/s.")
end

return PedalSettingsPanel
