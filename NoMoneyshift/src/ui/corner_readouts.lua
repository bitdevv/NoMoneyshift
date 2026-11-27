-- app/NoMoneyshift/src/ui/corner_readouts.lua
-- Presentation module: small readouts in the window's top corners, outside
-- the gauge arc, each a label over a value. Lap average speed sits top-left,
-- current lap time top-right. Call inside the HUD's outline block.

local Primitives = require("src.ui.primitives")

local drawText = Primitives.text

local CornerReadouts = {}

-- Sizes as fractions of the gauge radius.
local LABEL_FONT, VALUE_FONT, HALF_WIDTH = 0.13, 0.22, 0.45
-- Shift up by a quarter of the HUD speed font (SPEED_FONT 0.40 in hud.lua).
local NUDGE_UP = 0.1
local KMH_TO_MPH = 0.621371

local COLOR_LABEL = rgbm(1, 1, 1, 0.8)
local COLOR_VALUE = rgbm(1, 1, 1, 1)

local avgValue, lastAvgStep, lastAvgMph = "-- kmh", -1, false
local lapValue, lastLapStep = "00:00.0", -1

-- Value over label. `edge` is the left edge (Start) or right edge (End).
local function drawPair(label, value, r, edge, top, align)
    local half, labelSize, valueSize = r * HALF_WIDTH, r * LABEL_FONT, r * VALUE_FONT
    local x = align == ui.Alignment.End and edge - half or edge + half
    local y = top + valueSize * 0.6 - r * NUDGE_UP
    drawText(value, valueSize, x, y, half, COLOR_VALUE, align)
    drawText(label, labelSize, x, y + (labelSize + valueSize) * 0.6, half, COLOR_LABEL, align)
end

--- Bottom edge of a corner readout's label, in px (same layout as drawPair).
-- @param r number Gauge radius
-- @param top number Top edge of the free area in px
-- @return number
function CornerReadouts.bottom(r, top)
    local labelSize, valueSize = r * LABEL_FONT, r * VALUE_FONT
    return top + valueSize * 1.2 + labelSize * 1.1 - r * NUDGE_UP
end

--- Lap average speed, top-left, as "123 kmh" over "AVG" ("--" until the lap
-- has enough data).
-- @param avgKmh number|nil Lap average in km/h
-- @param useMph boolean Show mph instead of km/h
-- @param r number Gauge radius (sizes scale with it)
-- @param left number Left edge of the free area in px
-- @param top number Top edge of the free area in px
function CornerReadouts.drawAverage(avgKmh, useMph, r, left, top)
    local step = avgKmh and math.floor(avgKmh * (useMph and KMH_TO_MPH or 1) + 0.5) or -1
    if step ~= lastAvgStep or useMph ~= lastAvgMph then
        lastAvgStep, lastAvgMph = step, useMph
        local unit = useMph and "mph" or "kmh"
        avgValue = step < 0 and ("-- " .. unit) or string.format("%d %s", step, unit)
    end
    drawPair("AVG", avgValue, r, left, top, ui.Alignment.Start)
end

--- Current lap time, top-right, as mm:ss.t over "LAP".
-- @param lapTimeMs integer Time of the current lap
-- @param r number Gauge radius (sizes scale with it)
-- @param right number Right edge of the free area in px
-- @param top number Top edge of the free area in px
function CornerReadouts.drawLapTime(lapTimeMs, r, right, top)
    local tenths = math.floor(math.max(0, lapTimeMs or 0) / 100)
    if tenths ~= lastLapStep then
        lastLapStep = tenths
        lapValue = string.format("%02d:%02d.%d", math.floor(tenths / 600), math.floor(tenths / 10) % 60, tenths % 10)
    end
    drawPair("LAP", lapValue, r, right, top, ui.Alignment.End)
end

return CornerReadouts
