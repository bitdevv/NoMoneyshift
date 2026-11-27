-- app/NoMoneyshift/src/ui/pedal_graph.lua
-- Presentation module: scrolling pedal trace (newest sample at the right
-- edge) with ABS and per-wheel lockup lanes underneath.
--
-- Handbrake (optional), clutch, throttle and brake are lines; the brake line
-- turns amber wherever ABS was acting. Each lane is a thin strip filled over
-- the stretches where its flag was set: one ABS lane (only for cars with ABS
-- switched on), then FL, FR, RL and RR lockups (optional).

local PedalColors = require("src.ui.pedal_colors")
local ColumnMerge = require("src.core.column_merge")

local mergeColumns = ColumnMerge.build

local COLOR_PLOT = PedalColors.PLOT
local COLOR_GRID = PedalColors.GRID
local COLOR_LANE = PedalColors.LANE
local COLOR_GAS = PedalColors.GAS
local COLOR_BRAKE = PedalColors.BRAKE
local COLOR_CLUTCH = PedalColors.CLUTCH
local COLOR_HANDBRAKE = PedalColors.HANDBRAKE
local COLOR_ABS = PedalColors.ABS
local COLOR_LOCK = PedalColors.LOCK
local max, min = math.max, math.min

local PedalGraph = {}

local LINE_WIDTH = 2
local ABS_LINE_WIDTH = 3

-- Reused vectors: no per-frame vec2 allocations while drawing.
local p1 = vec2()
local p2 = vec2()
-- Reused merge output, one series at a time.
local merged = ColumnMerge.new()

-- Layout of the current draw call (set by PedalGraph.draw).
local x0, y0, x1, y1, stepX = 0, 0, 0, 0, 1
local base, cap, count = 0, 1, 0

local function slot(k)
    return (base + k) % cap + 1
end

local function sampleX(k)
    return x1 - (count - k) * stepX
end

local function sampleY(v)
    return y1 - v * (y1 - y0)
end

-- Merged to at most two points per pixel column (ColumnMerge), so a long
-- history costs no more to draw than a short one.
local function drawSeries(trace, values, color)
    if count < 2 then return end
    mergeColumns(merged, trace, values, x1, stepX)
    local xs, vs = merged.x, merged.v
    ui.pathClear()
    for i = 1, merged.n do
        p1:set(xs[i], sampleY(vs[i]))
        ui.pathLineTo(p1)
    end
    ui.pathStroke(color, false, LINE_WIDTH)
end

-- Amber brake segments ending at samples taken while ABS was acting.
local function drawAbsBrake(trace)
    local brake, abs = trace.brake, trace.abs
    for k = 2, count do
        local i = slot(k)
        if abs[i] then
            p1:set(sampleX(k - 1), sampleY(brake[slot(k - 1)]))
            p2:set(sampleX(k), sampleY(brake[i]))
            ui.drawLine(p1, p2, COLOR_ABS, ABS_LINE_WIDTH)
        end
    end
end

local function fillRun(a, b, top, height, color)
    local half = stepX / 2
    p1:set(max(x0, sampleX(a) - half), top)
    p2:set(min(x1, max(sampleX(b) + half, sampleX(a) + 1)), top + height)
    ui.drawRectFilled(p1, p2, color)
end

-- One filled rect per stretch of consecutive set flags.
local function drawLane(flags, top, height, color)
    p1:set(x0, top)
    p2:set(x1, top + height)
    ui.drawRectFilled(p1, p2, COLOR_LANE)
    local start = nil
    for k = 1, count do
        local on = flags[slot(k)]
        if on and not start then start = k end
        if not on and start then
            fillRun(start, k - 1, top, height, color)
            start = nil
        end
    end
    if start then fillRun(start, count, top, height, color) end
end

local function drawPlot()
    p1:set(x0, y0)
    p2:set(x1, y1)
    ui.drawRectFilled(p1, p2, COLOR_PLOT)
    p1:set(x0, (y0 + y1) / 2)
    p2:set(x1, (y0 + y1) / 2)
    ui.drawLine(p1, p2, COLOR_GRID, 1)
end

--- Draws the trace into the plot rect and the lanes below it.
-- @param trace table From PedalTrace.new
-- @param rect table Layout: x0, y0, x1, y1 (plot), laneTop, laneHeight, laneStep
-- @param view table hasAbs (ABS lane first), showHandbrake, showLocks
function PedalGraph.draw(trace, rect, view)
    x0, y0, x1, y1 = rect.x0, rect.y0, rect.x1, rect.y1
    cap, count = trace.cap, trace.count
    base = trace.head - count - 1
    stepX = (x1 - x0) / max(1, cap - 1)
    drawPlot()
    if view.showHandbrake then drawSeries(trace, trace.handbrake, COLOR_HANDBRAKE) end
    drawSeries(trace, trace.clutch, COLOR_CLUTCH)
    drawSeries(trace, trace.gas, COLOR_GAS)
    drawSeries(trace, trace.brake, COLOR_BRAKE)
    drawAbsBrake(trace)
    local top, h, step = rect.laneTop, rect.laneHeight, rect.laneStep
    if view.hasAbs then
        drawLane(trace.abs, top, h, COLOR_ABS)
        top = top + step
    end
    if not view.showLocks then return end
    for w = 1, #trace.lock do
        drawLane(trace.lock[w], top + (w - 1) * step, h, COLOR_LOCK)
    end
end

return PedalGraph
