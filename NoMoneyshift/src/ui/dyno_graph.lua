-- app/NoMoneyshift/src/ui/dyno_graph.lua
-- Presentation module: classic dyno sheet (power and torque against engine
-- rpm, one shared value scale labelled on both sides). Draws the modelled
-- DynoCurve, the measured DynoRun pull, a live rpm marker and, below the rpm
-- axis, the legend. Axis labels are formatted once per dyno.

local Primitives = require("src.ui.primitives")
local DynoLegend = require("src.ui.dyno_legend")
local DynoHover = require("src.ui.dyno_hover")

local drawText = Primitives.text
local drawLegend = DynoLegend.draw
local drawHover = DynoHover.draw

local DynoGraph = {}

-- Window frame in px: title bar on top, room for axis labels on the sides;
-- below the plot: rpm labels, axis title, then the legend.
local TITLE_BAR_HEIGHT = 22
local MARGIN_SIDE = 40
local AXIS_BELOW = 38
local MARGIN_BOTTOM = AXIS_BELOW + DynoLegend.HEIGHT + 6
-- Leaves a row above the plot for the axis titles.
local MARGIN_TOP = 24
local FONT = 11
local CURVE_WIDTH = 2
local RPM_LINE_WIDTH = 1.5

local COLOR_BACKGROUND = rgbm(0.08, 0.08, 0.09, 0.85)
local COLOR_GRID = rgbm(1, 1, 1, 0.12)
local COLOR_FRAME = rgbm(1, 1, 1, 0.4)
local COLOR_TEXT = rgbm(1, 1, 1, 0.85)
local COLOR_RPM = rgbm(1, 1, 1, 0.7)
local COLORS = {
    power = rgbm(0.9, 0.12, 0.12, 1),
    torque = rgbm(1, 0.5, 0.5, 1),
    measuredPower = rgbm(0.2, 0.55, 1, 1),
    measuredTorque = rgbm(0.55, 0.8, 1, 1),
}

-- Reused vectors: no per-frame vec2 allocations while drawing.
local winMin = vec2()
local winMax = vec2()
local p1 = vec2()
local p2 = vec2()

-- Plot rectangle in window px, set each frame by DynoGraph.draw.
local left, top, right, bottom = 0, 0, 0, 0

-- Labels of the dyno they were built for (rebuilt only when it changes).
local labelsFor = nil
local xLabels, yLabels = {}, {}
local powerTitle, torqueTitle = "", ""

local function buildLabels(dyno)
    labelsFor = dyno
    xLabels, yLabels = {}, {}
    powerTitle = string.format("Power (%s)", dyno.powerUnit.label)
    torqueTitle = string.format("Torque (%s)", dyno.torqueUnit.label)
    for x = dyno.xMin, dyno.xMax, dyno.xStep do
        xLabels[#xLabels + 1] = string.format("%.1f", x / 1000)
    end
    for y = dyno.yMin, dyno.yMax + dyno.yStep / 2, dyno.yStep do
        yLabels[#yLabels + 1] = string.format("%g", y)
    end
end

local function toX(dyno, rpm)
    return left + (right - left) * (rpm - dyno.xMin) / (dyno.xMax - dyno.xMin)
end

-- Clamped to the plot so a measured value above the scale stays inside it.
local function toY(dyno, value)
    local y = bottom - (bottom - top) * (value - dyno.yMin) / (dyno.yMax - dyno.yMin)
    return math.max(top, math.min(bottom, y))
end

local function line(x1, y1, x2, y2, color, width)
    p1:set(x1, y1)
    p2:set(x2, y2)
    ui.drawLine(p1, p2, color, width or 1)
end

local function drawGrid(dyno)
    for i = 1, #xLabels do
        local x = toX(dyno, dyno.xMin + (i - 1) * dyno.xStep)
        line(x, top, x, bottom, COLOR_GRID)
        drawText(xLabels[i], FONT, x, bottom + FONT, MARGIN_SIDE, COLOR_TEXT)
    end
    for i = 1, #yLabels do
        local y = toY(dyno, dyno.yMin + (i - 1) * dyno.yStep)
        line(left, y, right, y, COLOR_GRID)
        drawText(yLabels[i], FONT, left - MARGIN_SIDE / 2, y, MARGIN_SIDE / 2, COLOR_TEXT)
        drawText(yLabels[i], FONT, right + MARGIN_SIDE / 2, y, MARGIN_SIDE / 2, COLOR_TEXT)
    end
    p1:set(left, top)
    p2:set(right, bottom)
    ui.drawRect(p1, p2, COLOR_FRAME)
    drawText("Engine RPM (x1000)", FONT, (left + right) / 2, bottom + FONT * 2.4, right - left, COLOR_TEXT)
end

local function drawSeries(dyno, values, color)
    ui.pathClear()
    for i = 1, dyno.n do
        p1:set(toX(dyno, dyno.rpm[i]), toY(dyno, values[i]))
        ui.pathLineTo(p1)
    end
    ui.pathStroke(color, false, CURVE_WIDTH)
end

-- Measured pull: only grid points that were recorded, joined in rpm order.
local function drawMeasured(dyno, run, values, color)
    if run.count < 2 then return end
    ui.pathClear()
    for i = 1, run.n do
        if run.has[i] then
            p1:set(toX(dyno, dyno.rpm[i]), toY(dyno, values[i]))
            ui.pathLineTo(p1)
        end
    end
    ui.pathStroke(color, false, CURVE_WIDTH)
end

local function drawRpmLine(dyno, rpm)
    if not rpm or rpm < dyno.xMin or rpm > dyno.xMax then return end
    local x = toX(dyno, rpm)
    line(x, top, x, bottom, COLOR_RPM, RPM_LINE_WIDTH)
end

--- Renders the dyno sheet, scaled to the current window size.
-- @param dyno table|nil From DynoCurve.build
-- @param run table|nil From DynoRun.new (measured pull)
-- @param rpm number|nil Live engine rpm (vertical marker)
-- @param message string|nil Shown instead when there is no dyno
-- @return boolean True when the measured pull's Reset button was clicked
-- @return number|nil New pull stop time when the hover slider moved
function DynoGraph.draw(dyno, run, rpm, message)
    local size = ui.windowSize()
    winMin:set(0, 0)
    winMax:set(size.x, size.y)
    ui.drawRectFilled(winMin, winMax, COLOR_BACKGROUND)
    if not dyno or not run then
        drawText(message or "No power curve", FONT, size.x / 2, size.y / 2, size.x / 2, COLOR_TEXT)
        return false
    end
    if labelsFor ~= dyno then buildLabels(dyno) end
    left, right = MARGIN_SIDE, size.x - MARGIN_SIDE
    top, bottom = TITLE_BAR_HEIGHT + MARGIN_TOP, size.y - MARGIN_BOTTOM
    if right - left < 10 or bottom - top < 10 then return false end

    drawGrid(dyno)
    drawSeries(dyno, dyno.torque, COLORS.torque)
    drawSeries(dyno, dyno.power, COLORS.power)
    drawMeasured(dyno, run, run.torque, COLORS.measuredTorque)
    drawMeasured(dyno, run, run.power, COLORS.measuredPower)
    drawRpmLine(dyno, rpm)
    -- Until a pull starts, say why frames are not being measured.
    if run.count == 0 and run.waiting then
        drawText(run.waiting, FONT, (left + right) / 2, top + FONT, (right - left) / 2, COLOR_TEXT)
    end
    drawText(powerTitle, FONT, left, top - MARGIN_TOP / 2, MARGIN_SIDE, COLORS.power)
    drawText(torqueTitle, FONT, right, top - MARGIN_TOP / 2, MARGIN_SIDE * 1.5, COLORS.torque)
    local reset = drawLegend(dyno, run, left, right, bottom + AXIS_BELOW, COLORS)
    return reset, drawHover(run.stopSeconds, (left + right) / 2, top - MARGIN_TOP / 2)
end

return DynoGraph
