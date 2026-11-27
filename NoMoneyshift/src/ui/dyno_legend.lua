-- app/NoMoneyshift/src/ui/dyno_legend.lua
-- Presentation module: dyno sheet legend below the rpm axis. Row one holds the
-- modelled peaks, row two the measured pull's peaks plus its Reset button.

local Primitives = require("src.ui.primitives")

local drawText = Primitives.text

local DynoLegend = {}

local FONT = 11
local ROW_HEIGHT = 20
local SWATCH = 8
local BUTTON_WIDTH = 56
local BUTTON_HEIGHT = 18

local COLOR_TEXT = rgbm(1, 1, 1, 0.85)
local COLOR_BACKING = rgbm(0, 0, 0, 0.6)

--- Total legend height in px (for the window layout).
DynoLegend.HEIGHT = ROW_HEIGHT * 2 + 4

-- Reused vectors: no per-frame vec2 allocations while drawing.
local p1 = vec2()
local p2 = vec2()
local buttonSize = vec2(BUTTON_WIDTH, BUTTON_HEIGHT)

-- Modelled labels follow their dyno; measured labels are re-formatted only
-- when a peak moves by a displayed step.
local modelFor = nil
local powerLabel, torqueLabel = "", ""
local measuredPowerLabel, measuredTorqueLabel = "", ""
local lastPowerStep, lastTorqueStep = -1, -1

local function peakLabel(name, value, unit, rpm)
    if value <= 0 then return string.format("%s = --", name) end
    return string.format("%s = %.2f %s at %d rpm", name, value, unit, rpm)
end

local function refreshLabels(dyno, run)
    local powerUnit, torqueUnit = dyno.powerUnit.label, dyno.torqueUnit.label
    if modelFor ~= dyno then
        modelFor = dyno
        powerLabel = peakLabel("Max Power", dyno.peakPower, powerUnit, dyno.peakPowerRpm)
        torqueLabel = peakLabel("Max Torque", dyno.peakTorque, torqueUnit, dyno.peakTorqueRpm)
        -- Units may have changed: re-format the measured labels too.
        lastPowerStep, lastTorqueStep = -1, -1
    end
    local powerStep, torqueStep = math.floor(run.peakPower * 100), math.floor(run.peakTorque * 100)
    if powerStep ~= lastPowerStep then
        lastPowerStep = powerStep
        measuredPowerLabel = peakLabel("Measured Power", run.peakPower, powerUnit, run.peakPowerRpm)
    end
    if torqueStep ~= lastTorqueStep then
        lastTorqueStep = torqueStep
        measuredTorqueLabel = peakLabel("Measured Torque", run.peakTorque, torqueUnit, run.peakTorqueRpm)
    end
end

local function entry(text, x, y, width, color)
    p1:set(x, y - SWATCH / 2)
    p2:set(x + SWATCH, y + SWATCH / 2)
    ui.drawRectFilled(p1, p2, color)
    local half = (width - SWATCH - 4) / 2
    drawText(text, FONT, x + SWATCH + 4 + half, y, half, COLOR_TEXT, ui.Alignment.Start)
end

-- @return boolean True when Reset was clicked
local function resetButton(x, y)
    p1:set(x, y - BUTTON_HEIGHT / 2)
    ui.setCursor(p1)
    return ui.button("Reset", buttonSize)
end

--- Draws the legend in the strip starting at (left, top).
-- @param dyno table From DynoCurve.build
-- @param run table From DynoRun.new
-- @param left number
-- @param right number
-- @param top number
-- @param colors table { power, torque, measuredPower, measuredTorque } (rgbm)
-- @return boolean True when Reset was clicked
function DynoLegend.draw(dyno, run, left, right, top, colors)
    refreshLabels(dyno, run)
    p1:set(left, top)
    p2:set(right, top + DynoLegend.HEIGHT)
    ui.drawRectFilled(p1, p2, COLOR_BACKING)
    local textRight = right - BUTTON_WIDTH - 8
    local col = (textRight - left - 8) / 2
    local y1, y2 = top + 2 + ROW_HEIGHT / 2, top + 2 + ROW_HEIGHT * 1.5
    entry(powerLabel, left + 6, y1, col, colors.power)
    entry(torqueLabel, left + 6 + col, y1, col, colors.torque)
    entry(measuredPowerLabel, left + 6, y2, col, colors.measuredPower)
    entry(measuredTorqueLabel, left + 6 + col, y2, col, colors.measuredTorque)
    if run.count == 0 then return false end
    return resetButton(textRight + 4, y2)
end

return DynoLegend
