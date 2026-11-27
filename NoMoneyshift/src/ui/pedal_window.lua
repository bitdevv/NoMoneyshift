-- app/NoMoneyshift/src/ui/pedal_window.lua
-- Window controller for the pedal trace: owns the PedalTrace, feeds it the
-- car's pedals, handbrake, ABS activity and per-wheel lockups each frame,
-- lays out the window and connects its settings panel to the settings.
--
-- Lockup input per wheel: tyre surface speed (angular speed x radius)
-- against the wheel's ground speed along its heading (velocity . look), so
-- cornering and sliding sideways do not read as a lockup.
--
-- Layout: the plot and the bars share the same top and bottom; the bar
-- percentages sit in a strip above both, the lanes below the plot.

local PedalTrace = require("src.core.pedal_trace")
local WheelLock = require("src.core.wheel_lock")
local FlagHold = require("src.core.flag_hold")
local PedalGraph = require("src.ui.pedal_graph")
local PedalBars = require("src.ui.pedal_bars")
local PedalColors = require("src.ui.pedal_colors")
local PedalSettingsPanel = require("src.ui.pedal_settings_panel")

local traceStep = PedalTrace.step
local setSeconds = PedalTrace.setSeconds
local isLocked = WheelLock.isLocked
local holdStep = FlagHold.step
local setHoldSeconds = FlagHold.setSeconds
local drawGraph = PedalGraph.draw
local drawBars = PedalBars.draw
local barsWidth = PedalBars.width
local COLOR_BACKGROUND = PedalColors.BACKGROUND

local PedalWindow = {}

local TITLE_BAR_HEIGHT = 22
local PAD = 6
local LANE_HEIGHT = 6
local LANE_STEP = 9
-- Space between the plot and the first lane.
local LANE_GAP = 4
local WHEELS = PedalTrace.WHEELS

local trace = PedalTrace.new()
local flagHold = FlagHold.new(1 + WHEELS)
-- Reused every frame: this frame's inputs (also the bars' view model).
local live = { gas = 0, brake = 0, clutch = 0, handbrake = 0, abs = false, locks = {} }
for w = 1, WHEELS do live.locks[w] = false end
-- What to draw: hasAbs = ABS fitted and switched on (ABS lane shown).
local view = { hasAbs = false, showHandbrake = true, showLocks = true }
local layout = { x0 = 0, y0 = 0, x1 = 0, y1 = 0, barsX = 0, laneTop = 0,
    laneHeight = LANE_HEIGHT, laneStep = LANE_STEP }

local p1 = vec2()
local p2 = vec2()

-- Raw ABS and lockup flags pulse; they are held briefly so the lanes and
-- labels show one steady event (flag 1 = ABS, 1 + w = wheel w).
local function readFlags(car, dt)
    live.abs = holdStep(flagHold, 1, view.hasAbs and car.absInAction or false, dt)
    local wheels = car.wheels
    for w = 1, WHEELS do
        local wheel = wheels[w - 1]
        local locked = isLocked(wheel.angularSpeed * wheel.tyreRadius, wheel.velocity:dot(wheel.look))
        live.locks[w] = holdStep(flagHold, 1 + w, locked, dt)
    end
end

--- Feeds the trace with this frame's inputs.
-- @param car ac.StateCar
-- @param dt number Frame time in seconds (pass 0 while paused)
-- @param settings table Plain settings copy (pedalTraceSeconds, pedalShow*)
function PedalWindow.update(car, dt, settings)
    setSeconds(trace, settings.pedalTraceSeconds)
    setHoldSeconds(flagHold, settings.pedalFlagHoldMs / 1000)
    view.showHandbrake, view.showLocks = settings.pedalShowHandbrake, settings.pedalShowLockups
    -- CSP clutch is 1 with the pedal released; the graph shows pedal travel.
    live.gas, live.brake, live.clutch, live.handbrake = car.gas, car.brake, 1 - car.clutch, car.handbrake
    view.hasAbs = (car.absModes or 0) > 0 and (car.absMode or 0) > 0
    readFlags(car, dt)
    traceStep(trace, dt, live.gas, live.brake, live.clutch, live.handbrake, live.abs, live.locks)
end

local function computeLayout(size)
    local lanes = (view.hasAbs and 1 or 0) + (view.showLocks and WHEELS or 0)
    local lanesHeight = 0
    if lanes > 0 then lanesHeight = LANE_GAP + lanes * LANE_STEP - (LANE_STEP - LANE_HEIGHT) end
    layout.barsX = size.x - PAD - barsWidth(view.showHandbrake)
    layout.x0, layout.x1 = PAD, layout.barsX - PAD
    layout.y0 = TITLE_BAR_HEIGHT + PedalBars.LABEL_HEIGHT
    layout.y1 = size.y - PAD - lanesHeight
    layout.laneTop = layout.y1 + LANE_GAP
end

--- Draws the pedal window.
function PedalWindow.draw()
    local size = ui.windowSize()
    computeLayout(size)
    p1:set(0, TITLE_BAR_HEIGHT - PAD)
    p2:set(size.x, size.y)
    ui.drawRectFilled(p1, p2, COLOR_BACKGROUND)
    if layout.y1 - layout.y0 < 10 or layout.x1 - layout.x0 < 20 then return end
    drawGraph(trace, layout, view)
    drawBars(live, layout, view)
end

--- Draws the pedal settings controls into the persisted settings.
-- @param stored table Persisted settings
PedalWindow.drawSettings = PedalSettingsPanel.draw

return PedalWindow
