-- app/NoMoneyshift/NoMoneyshift.lua
-- Main entry point for CSP (Filename matches folder name)

local HUD = require("src.ui.hud")
local SettingsPanel = require("src.ui.settings_panel")
local CarSpecs = require("src.data.car_specs")
local Settings = require("src.data.settings")
local TorqueCurve = require("src.core.torque_curve")
local ShiftPoints = require("src.core.shift_points")
local LapAverage = require("src.core.lap_average")
local AutoShift = require("src.core.auto_shift")
local ShiftThrottle = require("src.core.shift_throttle")
local Gearbox = require("src.data.gearbox")
local ShifterMode = require("src.data.shifter_mode")
local DynoWindow = require("src.ui.dyno_window")
local GWindow = require("src.ui.g_window")
local PedalWindow = require("src.ui.pedal_window")
local SteerWindow = require("src.ui.steer_window")
local ShenanigansWindow = require("src.ui.shenanigans_window")
local Shenanigans = require("src.data.shenanigans")

local drawHUD = HUD.draw
local updateDyno = DynoWindow.update
local updateG = GWindow.update
local updatePedals = PedalWindow.update
local updateSteer = SteerWindow.update
local advise = ShiftPoints.advise
local refreshRatios = CarSpecs.refreshRatios
local updateAverage = LapAverage.update
local lapAverageValue = LapAverage.value
local lapElapsedMs = LapAverage.elapsedMs
local autoShiftStep = AutoShift.step
local roadRpm = AutoShift.roadRpm
local requestShift = Gearbox.request
local overrideGas = Gearbox.overrideGas
local startLift = ShiftThrottle.start
local liftStep = ShiftThrottle.step
local cancelLift = ShiftThrottle.cancel

-- Window IDs from manifest.ini. Each window's per-frame logic runs only while
-- that window is open (the script itself stays loaded while any one is).
local WINDOW_MAIN = "noshift"
local WINDOW_DYNO = "dyno"
local WINDOW_G = "gforce"
local WINDOW_PEDALS = "pedals"
local WINDOW_STEER = "steering"
local WINDOW_SHENANIGANS = "shenanigans"
-- Older CSP without ac.isWindowOpen: treat every window as open.
local isWindowOpen = ac.isWindowOpen or function(_) return true end
local CAR_INDEX = 0
-- Setup changes (gear ratios) are picked up by polling live physics.
local RATIO_POLL_SECONDS = 1.0
local car = ac.getCar(CAR_INDEX)
local sim = ac.getSim()
-- `stored` is the persisted storage table (metamethod access); `settings` is a
-- plain copy for cheap per-frame reads, refreshed from the settings window.
local stored = Settings.load()
local settings = Settings.copy(stored)
GWindow.applySettings(settings)

local function setRestoreHShifter(value)
    stored.restoreHShifter = value
    settings.restoreHShifter = value
end
local lapAverage = LapAverage.new()
local autoShift = AutoShift.new()
local shiftThrottle = ShiftThrottle.new()
-- Reused every frame (no per-frame allocation): live inputs for AutoShift.
local autoInput = { gear = 0, rpm = 0, gas = 0, clutch = 1, roadRpm = nil }
-- Driven tyre radius, refreshed with the ratio poll (changes only with setup / wear).
local tyreRadius = 0

-- Also the HUD's view model: points, advice, message, boostMax, avgKmh, lapTimeMs.
-- autoShiftStatus explains in the settings window why auto shift is idle.
local state = {
    spec = nil,
    curve = nil,
    points = nil,
    advice = nil,
    message = nil,
    boostMax = 0.0,
    avgKmh = nil,
    lapTimeMs = 0,
    autoShiftStatus = nil,
    ratioTimer = 0.0,
}

-- Auto shift needs sequential input: switch the H-shifter off when auto shift
-- turns on, and back on when it turns off (only if we were the ones who
-- switched it). Runs on changes only; controls.ini is not touched per frame.
local appliedAutoShift = nil

-- @return boolean True when auto shift was just switched on or off
local function syncShifterMode()
    if settings.autoShift == appliedAutoShift then return false end
    appliedAutoShift = settings.autoShift
    if appliedAutoShift then
        if ShifterMode.useSequential() then setRestoreHShifter(true) end
    elseif settings.restoreHShifter then
        -- Also covers a restore left pending by a crash while auto shift was on.
        ShifterMode.restoreHPattern()
        setRestoreHShifter(false)
    end
    return true
end

-- Final drive (setup-adjusted) and driven tyre radius for road-speed rpm.
local function refreshRoadSpeedInputs()
    if not state.spec or not car then return end
    CarSpecs.refreshFinal(CAR_INDEX, state.spec)
    tyreRadius = CarSpecs.drivenTyreRadius(car, state.spec.drivenWheels)
end

-- Eases the throttle off for the car's upshift time after an upshift request,
-- and hands the pedal back once it is over (or the feature is off / idle).
local function updateShiftThrottle(cmd, dt)
    if cmd == ShiftPoints.UP and settings.shiftThrottleLift then
        startLift(shiftThrottle, state.spec.upshiftSeconds, car.gas)
    end
    local keep = settings.shiftThrottleKeepPercent / 100
    local gas = settings.shiftThrottleLift and liftStep(shiftThrottle, dt, keep) or nil
    if gas == nil then cancelLift(shiftThrottle) end
    overrideGas(CAR_INDEX, gas, car)
end

-- Hands throttle and gear requests back to the driver.
local function releaseControls()
    cancelLift(shiftThrottle)
    overrideGas(CAR_INDEX, nil, car)
    requestShift(CAR_INDEX, nil)
end

-- Gives the H-shifter back if auto shift had switched it off.
local function restoreShifter()
    if not settings.restoreHShifter then return end
    ShifterMode.restoreHPattern()
    setRestoreHShifter(false)
end

-- Shifts for the driver at the optimal points while the setting is on.
-- Stands down while AC's own auto-shifter is active so the two never fight.
local function updateAutoShift(dt)
    if not settings.autoShift then
        releaseControls()
        state.autoShiftStatus = nil
        return
    end
    if car.autoShift then
        releaseControls()
        state.autoShiftStatus = "Idle: AC's own automatic gearbox assist is on"
        return
    end
    local gear = car.gear
    autoInput.gear, autoInput.rpm, autoInput.gas, autoInput.clutch = gear, car.rpm, car.gas, car.clutch
    -- Road speed in engine rpm: wheelspin and lockups cannot fake a shift point.
    autoInput.roadRpm = roadRpm(car.speedKmh, state.spec.ratios[gear], state.spec.final, tyreRadius)
    local cmd = autoShiftStep(autoShift, state.points, autoInput, dt, settings.shiftLeadMs / 1000)
    updateShiftThrottle(cmd, dt)
    if requestShift(CAR_INDEX, cmd) then
        state.autoShiftStatus = nil
    else
        state.autoShiftStatus = "Unavailable: CSP refused the controls override"
    end
end

-- The upshift ceiling only applies while auto shift is on; manual cues keep
-- the true optimum (which may be the limiter itself).
local function rebuildPoints()
    if not state.curve then return end
    local ceiling = settings.autoShift and settings.upshiftCeilingPercent / 100 or 1
    local points, err = ShiftPoints.compute(state.curve, state.spec.ratios, state.spec.limiter,
        settings.safeRevPercent / 100, ceiling)
    state.points = points
    state.message = err
end

local function init()
    local spec, err = CarSpecs.load(CAR_INDEX)
    if not spec then
        state.message = err
        return
    end
    local curve, curveErr = TorqueCurve.new(spec.rpm, spec.nm, spec.turbos)
    if not curve then
        state.message = curveErr
        return
    end
    state.spec, state.curve = spec, curve
    state.boostMax = TorqueCurve.gaugeMaxBoost(curve, spec.turbos)
    DynoWindow.init(curve, spec.limiter, settings)
    refreshRatios(CAR_INDEX, spec.ratios)
    refreshRoadSpeedInputs()
    rebuildPoints()
end

init()

-- Auto shift only runs while the app is loaded (window open, LAZY = FULL), so
-- give the H-shifter back when the app unloads; the next load switches it
-- off again. The persisted restoreHShifter flag covers a crash in between.
ac.onRelease(restoreShifter)

-- The main window closed while another window keeps the script loaded: stop
-- auto shifting and give the controls and H-shifter back. Clearing
-- appliedAutoShift makes the next open switch the shifter mode again.
local mainWasOpen = false
local function closeMain()
    releaseControls()
    restoreShifter()
    appliedAutoShift = nil
    state.autoShiftStatus = nil
end

-- Gear / tachometer window: shift cues, auto shift, lap average and time.
local function updateMain(dt, paused)
    if syncShifterMode() then rebuildPoints() end
    updateAverage(lapAverage, car.lapCount, car.lapTimeMs, car.speedKmh, paused and 0 or dt)
    state.avgKmh = lapAverageValue(lapAverage)
    state.lapTimeMs = lapElapsedMs(lapAverage)
    if not state.points then return end
    state.ratioTimer = state.ratioTimer + dt
    if state.ratioTimer >= RATIO_POLL_SECONDS then
        state.ratioTimer = 0.0
        if refreshRatios(CAR_INDEX, state.spec.ratios) then rebuildPoints() end
        refreshRoadSpeedInputs()
    end
    state.advice = advise(state.points, car.gear, car.rpm)
    if not paused then updateAutoShift(dt) end
end

function script.update(dt)
    if not car then return end
    local paused = sim and sim.isPaused
    local mainOpen = isWindowOpen(WINDOW_MAIN)
    if mainOpen then
        updateMain(dt, paused)
    elseif mainWasOpen then
        closeMain()
    end
    mainWasOpen = mainOpen
    if state.spec and not paused and isWindowOpen(WINDOW_DYNO) then
        updateDyno(CAR_INDEX, car, state.spec, dt)
    end
    if isWindowOpen(WINDOW_G) then updateG(car, paused and 0 or dt) end
    if isWindowOpen(WINDOW_PEDALS) then updatePedals(car, paused and 0 or dt, settings) end
    if isWindowOpen(WINDOW_STEER) then updateSteer(car, paused and 0 or dt, settings) end
    Shenanigans.update(isWindowOpen(WINDOW_SHENANIGANS), car, paused and 0 or dt, settings)
end

function script.windowMain(dt)
    if not car then return end
    local toggled, lapReset = drawHUD(dt, car, state, settings)
    if lapReset then LapAverage.restart(lapAverage) end
    if not toggled then return end
    -- Hover toggle: persist it; update() then switches shifter mode and
    -- rebuilds the shift points, same as toggling it in the settings.
    stored.autoShift = not stored.autoShift
    Settings.copy(stored, settings)
end

function script.windowDyno(dt)
    DynoWindow.draw(car, stored, settings, state.message)
end

function script.windowGForce(dt) GWindow.draw() end
function script.windowPedals(dt) PedalWindow.draw() end
function script.windowSteering(dt) SteerWindow.draw() end

-- Toggles write into the persisted settings; update() reads the plain copy.
function script.windowShenanigans(dt)
    ShenanigansWindow.draw(stored)
    Settings.copy(stored, settings)
end

-- Settings window callback: draw into the persisted settings, refresh the
-- plain copy, then let the window pick up the change (apply may be nil).
local function settingsWindow(draw, apply)
    return function(dt)
        draw(stored)
        Settings.copy(stored, settings)
        if apply then apply(settings) end
    end
end
script.windowGForceSettings = settingsWindow(GWindow.drawSettings, GWindow.applySettings)
script.windowDynoSettings = settingsWindow(DynoWindow.drawSettings, DynoWindow.applySettings)
-- The pedal and steering windows read their settings every update.
script.windowPedalsSettings = settingsWindow(PedalWindow.drawSettings, nil)
script.windowSteeringSettings = settingsWindow(SteerWindow.drawSettings, nil)

function script.windowSettings(dt)
    local pointsChanged = SettingsPanel.draw(stored, Settings.reset, state.autoShiftStatus)
    Settings.copy(stored, settings)
    -- "Reset to defaults" also covers the dyno and g-force settings.
    DynoWindow.applySettings(settings)
    GWindow.applySettings(settings)
    if pointsChanged then rebuildPoints() end
end
