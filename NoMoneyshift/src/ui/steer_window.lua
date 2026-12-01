-- app/NoMoneyshift/src/ui/steer_window.lua
-- Window controller for the steering / force feedback trace: owns the
-- SteerTrace, feeds it the steering wheel angle (as a share of the car's
-- steering lock) and AC's final FFB output each frame, lays out the window
-- and connects its settings panel to the settings.
--
-- Layout: the plot and the gauges share the same top and bottom; the FFB
-- percentage sits in a strip above both.

local SteerTrace = require("src.core.steer_trace")
local SteerGraph = require("src.ui.steer_graph")
local SteerGauges = require("src.ui.steer_gauges")
local SteerColors = require("src.ui.steer_colors")
local SteerSettingsPanel = require("src.ui.steer_settings_panel")

local traceStep = SteerTrace.step
local setSeconds = SteerTrace.setSeconds
local normalize = SteerTrace.normalize
local isClipping = SteerTrace.isClipping
local drawGraph = SteerGraph.draw
local drawGauges = SteerGauges.draw
local COLOR_BACKGROUND = SteerColors.BACKGROUND

local SteerWindow = {}

local TITLE_BAR_HEIGHT = 22
local PAD = 6

local trace = SteerTrace.new()
-- Reused every frame: this frame's inputs (also the gauges' view model).
local live = { steerDeg = 0, ffb = 0, clipping = false }
local view = { showSteer = true, showFfb = true }
local layout = { x0 = 0, y0 = 0, x1 = 0, y1 = 0, gaugesX = 0 }

local p1 = vec2()
local p2 = vec2()

--- Feeds the trace with this frame's inputs.
-- @param car ac.StateCar
-- @param dt number Frame time in seconds (pass 0 while paused)
-- @param settings table Plain settings copy (steerTraceSeconds, steerShow*)
function SteerWindow.update(car, dt, settings)
    setSeconds(trace, settings.steerTraceSeconds)
    view.showSteer, view.showFfb = settings.steerShowSteering, settings.steerShowFfb
    -- Replays and remote cars may carry no FFB value.
    local ffb = car.ffbFinal or 0
    live.steerDeg, live.ffb, live.clipping = car.steer or 0, ffb, isClipping(ffb)
    traceStep(trace, dt, normalize(live.steerDeg, car.steerLock or 0), ffb)
end

local function computeLayout(size)
    layout.gaugesX = size.x - PAD - SteerGauges.WIDTH
    layout.x0, layout.x1 = PAD, layout.gaugesX - PAD
    layout.y0 = TITLE_BAR_HEIGHT + SteerGauges.LABEL_HEIGHT
    layout.y1 = size.y - PAD
end

--- Draws the steering / FFB window.
function SteerWindow.draw()
    local size = ui.windowSize()
    computeLayout(size)
    p1:set(0, TITLE_BAR_HEIGHT - PAD)
    p2:set(size.x, size.y)
    ui.drawRectFilled(p1, p2, COLOR_BACKGROUND)
    if layout.y1 - layout.y0 < 10 or layout.x1 - layout.x0 < 20 then return end
    drawGraph(trace, layout, view)
    drawGauges(live, layout, view)
end

--- Draws the steering / FFB settings controls into the persisted settings.
-- @param stored table Persisted settings
SteerWindow.drawSettings = SteerSettingsPanel.draw

return SteerWindow
