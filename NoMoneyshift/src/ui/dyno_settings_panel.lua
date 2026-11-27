-- app/NoMoneyshift/src/ui/dyno_settings_panel.lua
-- Presentation module: contents of the dyno window's settings (title bar
-- button). Writes straight into the persisted settings table.

local SettingsControls = require("src.ui.settings_controls")
local DynoUnits = require("src.core.dyno_units")

local choice = SettingsControls.choice
local slider = SettingsControls.slider

local DynoSettingsPanel = {}

--- Draws the dyno settings controls.
-- @param settings table From Settings.load
function DynoSettingsPanel.draw(settings)
    choice(settings, "Power unit", "##dynoPowerUnit", "dynoPowerUnit",
        DynoUnits.POWER, DynoUnits.power(settings.dynoPowerUnit))
    choice(settings, "Torque unit", "##dynoTorqueUnit", "dynoTorqueUnit",
        DynoUnits.TORQUE, DynoUnits.torque(settings.dynoTorqueUnit))
    ui.separator()
    slider(settings, "Run stop time (rpm dropping)", "##dynoStop", "dynoStopSeconds", 0.1, 3, "%.1f s", 0.1)
    ui.textWrapped("A measured run ends once rpm has kept dropping this long. "
        .. "Changing a unit clears the measured run.")
end

return DynoSettingsPanel
