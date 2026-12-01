-- app/NoMoneyshift/src/ui/steer_graph.lua
-- Presentation module: scrolling steering and force feedback trace (newest
-- sample at the right edge). Both are signed around the centre line:
-- steering as a share of full lock (above = right), FFB as a share of full
-- scale. The FFB line turns red wherever it was clipping.

local SteerColors = require("src.ui.steer_colors")
local ColumnMerge = require("src.core.column_merge")

local mergeColumns = ColumnMerge.build

local COLOR_PLOT = SteerColors.PLOT
local COLOR_GRID = SteerColors.GRID
local COLOR_STEER = SteerColors.STEER
local COLOR_FFB = SteerColors.FFB
local COLOR_CLIP = SteerColors.CLIP
local max = math.max

local SteerGraph = {}

local LINE_WIDTH = 2
local CLIP_LINE_WIDTH = 3

-- Reused vectors: no per-frame vec2 allocations while drawing.
local p1 = vec2()
local p2 = vec2()
-- Reused merge output, one series at a time.
local merged = ColumnMerge.new()

-- Layout of the current draw call (set by SteerGraph.draw).
local x0, y0, x1, y1, mid, half, stepX = 0, 0, 0, 0, 0, 0, 1
local base, cap, count = 0, 1, 0

local function slot(k)
    return (base + k) % cap + 1
end

local function sampleX(k)
    return x1 - (count - k) * stepX
end

local function sampleY(v)
    return mid - v * half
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

-- Red FFB segments ending at samples taken while it was clipping.
local function drawClipping(trace)
    local ffb, clip = trace.ffb, trace.clip
    for k = 2, count do
        local i = slot(k)
        if clip[i] then
            p1:set(sampleX(k - 1), sampleY(ffb[slot(k - 1)]))
            p2:set(sampleX(k), sampleY(ffb[i]))
            ui.drawLine(p1, p2, COLOR_CLIP, CLIP_LINE_WIDTH)
        end
    end
end

local function drawGridLine(y)
    p1:set(x0, y)
    p2:set(x1, y)
    ui.drawLine(p1, p2, COLOR_GRID, 1)
end

local function drawPlot()
    p1:set(x0, y0)
    p2:set(x1, y1)
    ui.drawRectFilled(p1, p2, COLOR_PLOT)
    drawGridLine(mid)
    drawGridLine(mid - half / 2)
    drawGridLine(mid + half / 2)
end

--- Draws the trace into the plot rect.
-- @param trace table From SteerTrace.new
-- @param rect table Layout: x0, y0, x1, y1 (plot)
-- @param view table showSteer, showFfb
function SteerGraph.draw(trace, rect, view)
    x0, y0, x1, y1 = rect.x0, rect.y0, rect.x1, rect.y1
    mid, half = (y0 + y1) / 2, (y1 - y0) / 2
    cap, count = trace.cap, trace.count
    base = trace.head - count - 1
    stepX = (x1 - x0) / max(1, cap - 1)
    drawPlot()
    if view.showFfb then
        drawSeries(trace, trace.ffb, COLOR_FFB)
        drawClipping(trace)
    end
    if view.showSteer then drawSeries(trace, trace.steer, COLOR_STEER) end
end

return SteerGraph
