-- app/NoMoneyshift/src/ui/pedal_bars.lua
-- Presentation module: live (handbrake,) clutch, brake and throttle bars with
-- their percentage above, and the lane labels (ABS, FL, FR, RL, RR) next to
-- the trace's lanes, lit while that flag is set right now. The brake bar
-- turns amber while ABS is acting.
--
-- The bars span the plot's height exactly; the percentages sit in the
-- LABEL_HEIGHT strip above it.

local Primitives = require("src.ui.primitives")
local PedalColors = require("src.ui.pedal_colors")

local drawText = Primitives.text
local COLOR_BAR = PedalColors.BAR
local COLOR_TEXT = PedalColors.TEXT
local COLOR_DIM = PedalColors.DIM
local COLOR_GAS = PedalColors.GAS
local COLOR_BRAKE = PedalColors.BRAKE
local COLOR_CLUTCH = PedalColors.CLUTCH
local COLOR_HANDBRAKE = PedalColors.HANDBRAKE
local COLOR_ABS = PedalColors.ABS
local COLOR_LOCK = PedalColors.LOCK
local floor, max, min = math.floor, math.max, math.min

local PedalBars = {}

local BAR_WIDTH = 12
local BAR_GAP = 5
local FONT = 10
local LANE_FONT = 8
-- Room above the plot for the percentages.
PedalBars.LABEL_HEIGHT = FONT + 4
local WHEEL_NAMES = { "FL", "FR", "RL", "RR" }

-- Percentage labels 0..100, built once.
local PERCENT = {}
for i = 0, 100 do PERCENT[i] = tostring(i) end

-- Reused vectors: no per-frame vec2 allocations while drawing.
local p1 = vec2()
local p2 = vec2()

--- Width of the bar column.
-- @param showHandbrake boolean
-- @return number
function PedalBars.width(showHandbrake)
    local n = showHandbrake and 4 or 3
    return n * BAR_WIDTH + (n - 1) * BAR_GAP
end

-- @return number x of the next bar
local function drawBar(x, top, bottom, value, color)
    value = max(0, min(1, value or 0))
    p1:set(x, top)
    p2:set(x + BAR_WIDTH, bottom)
    ui.drawRectFilled(p1, p2, COLOR_BAR)
    p1:set(x, bottom - value * (bottom - top))
    ui.drawRectFilled(p1, p2, color)
    drawText(PERCENT[floor(value * 100 + 0.5)], FONT, x + BAR_WIDTH / 2, top - PedalBars.LABEL_HEIGHT / 2,
        BAR_WIDTH, COLOR_TEXT)
    return x + BAR_WIDTH + BAR_GAP
end

local function drawLaneLabel(text, x, y, half, on, color)
    drawText(text, LANE_FONT, x + half, y, half, on and color or COLOR_DIM, ui.Alignment.Start)
end

local function drawLaneLabels(live, rect, view)
    local x, half = rect.barsX, PedalBars.width(view.showHandbrake) / 2
    local y = rect.laneTop + rect.laneHeight / 2
    if view.hasAbs then
        drawLaneLabel("ABS", x, y, half, live.abs, COLOR_ABS)
        y = y + rect.laneStep
    end
    if not view.showLocks then return end
    for w = 1, #WHEEL_NAMES do
        drawLaneLabel(WHEEL_NAMES[w], x, y + (w - 1) * rect.laneStep, half, live.locks[w], COLOR_LOCK)
    end
end

--- Draws the bars and lane labels.
-- @param live table Current inputs: gas, brake, clutch, handbrake (0..1), abs, locks[1..4]
-- @param rect table Layout: barsX, y0, y1 (plot span), laneTop, laneHeight, laneStep
-- @param view table hasAbs, showHandbrake, showLocks
function PedalBars.draw(live, rect, view)
    local x, top, bottom = rect.barsX, rect.y0, rect.y1
    if view.showHandbrake then x = drawBar(x, top, bottom, live.handbrake, COLOR_HANDBRAKE) end
    x = drawBar(x, top, bottom, live.clutch, COLOR_CLUTCH)
    x = drawBar(x, top, bottom, live.brake, live.abs and COLOR_ABS or COLOR_BRAKE)
    drawBar(x, top, bottom, live.gas, COLOR_GAS)
    drawLaneLabels(live, rect, view)
end

return PedalBars
