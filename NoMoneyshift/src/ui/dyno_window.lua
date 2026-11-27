-- app/NoMoneyshift/src/ui/dyno_window.lua
-- Window controller for the dyno sheet: owns the modelled DynoCurve and the
-- measured DynoRun, feeds the run each frame and connects the window and its
-- settings panel to the persisted settings.

local DynoCurve = require("src.core.dyno_curve")
local DynoRun = require("src.core.dyno_run")
local DynoUnits = require("src.core.dyno_units")
local WheelPower = require("src.data.wheel_power")
local DynoGraph = require("src.ui.dyno_graph")
local DynoSettingsPanel = require("src.ui.dyno_settings_panel")

local drawGraph = DynoGraph.draw
local runStep = DynoRun.step
local coupledRpm = DynoRun.coupledRpm
local readWheelPower = WheelPower.read

local DynoWindow = {}

-- Car data the sheet is built from (kept for unit changes).
local curve, limiter = nil, nil
local dyno, run, message = nil, nil, nil
-- Reused every frame: live inputs for the measured pull.
local input = { rpm = 0, watts = 0, gas = 0, clutch = 1, gear = 0, coupledRpm = 0, hasData = false }

local function rebuild(settings)
    dyno, message = DynoCurve.build(curve, limiter, DynoUnits.power(settings.dynoPowerUnit),
        DynoUnits.torque(settings.dynoTorqueUnit))
    run = dyno and DynoRun.new(dyno, settings.dynoStopSeconds) or nil
end

--- Builds the sheet for the loaded car.
-- @param torqueCurve table From TorqueCurve.new
-- @param rpmLimiter number
-- @param settings table Plain settings copy
function DynoWindow.init(torqueCurve, rpmLimiter, settings)
    curve, limiter = torqueCurve, rpmLimiter
    rebuild(settings)
end

--- Feeds the measured pull with live power at the driven wheels.
-- @param carIndex integer
-- @param car ac.StateCar
-- @param spec table From CarSpecs.load (ratios, final, drivenWheels)
-- @param dt number
function DynoWindow.update(carIndex, car, spec, dt)
    if not run then return end
    local gear = car.gear
    input.rpm, input.gas, input.clutch, input.gear = car.rpm, car.gas, car.clutch, gear
    local watts, omega = readWheelPower(carIndex, car, spec.drivenWheels)
    input.watts, input.hasData = watts or 0, watts ~= nil
    input.coupledRpm = coupledRpm(omega, spec.ratios[gear], spec.final)
    runStep(run, input, dt)
end

-- Applies a new stop time to the setting and the pull in progress.
local function setStopSeconds(stored, settings, seconds)
    stored.dynoStopSeconds, settings.dynoStopSeconds = seconds, seconds
    if run then run.stopSeconds = seconds end
end

--- Draws the dyno window.
-- @param car ac.StateCar|nil
-- @param stored table Persisted settings
-- @param settings table Plain settings copy
-- @param fallbackMessage string|nil Shown when the car data failed to load
function DynoWindow.draw(car, stored, settings, fallbackMessage)
    local reset, stopSeconds = drawGraph(dyno, run, car and car.rpm, message or fallbackMessage)
    if reset then DynoRun.reset(run) end
    if stopSeconds then setStopSeconds(stored, settings, stopSeconds) end
end

--- Brings the sheet in line with the settings after they may have changed
-- (either settings window, including "Reset to defaults"). A unit change
-- rebuilds the sheet and clears the measured pull.
-- @param settings table Plain settings copy, already refreshed
function DynoWindow.applySettings(settings)
    if run then run.stopSeconds = settings.dynoStopSeconds end
    if not dyno then return end
    if dyno.powerUnit == DynoUnits.power(settings.dynoPowerUnit)
        and dyno.torqueUnit == DynoUnits.torque(settings.dynoTorqueUnit) then return end
    rebuild(settings)
end

--- Draws the dyno settings controls into the persisted settings; the caller
-- refreshes its plain copy and calls DynoWindow.applySettings afterwards.
-- @param stored table Persisted settings
DynoWindow.drawSettings = DynoSettingsPanel.draw

return DynoWindow
