-- app/NoMoneyshift/src/ui/steer_gauges.lua
-- Presentation module: live steering wheel dial and FFB strength bar to the
-- right of the trace.
--
-- The dial's marker turns with the real wheel (top = straight ahead), the
-- angle in degrees in its centre. The bar shows |FFB| as a share of full
-- scale with its percentage above, red with CLIP while it is saturated.

local Primitives = require("src.ui.primitives")
local SteerColors = require("src.ui.steer_colors")

local drawText = Primitives.text
local COLOR_BAR = SteerColors.BAR
local COLOR_TEXT = SteerColors.TEXT
local COLOR_DIM = SteerColors.DIM
local COLOR_STEER = SteerColors.STEER
local COLOR_FFB = SteerColors.FFB
local COLOR_CLIP = SteerColors.CLIP
local abs, floor, max, min, rad = math.abs, math.floor, math.max, math.min, math.rad
local sin, cos, HALF_PI = math.sin, math.cos, math.pi / 2

local SteerGauges = {}

local DIAL_SIZE = 64
local BAR_WIDTH = 12
local GAP = 8
local FONT = 10
local RING_WIDTH = 4
local MARKER_WIDTH = 3
local RING_SEGMENTS = 40
-- Room above the plot for the FFB percentage.
SteerGauges.LABEL_HEIGHT = FONT + 4
SteerGauges.WIDTH = DIAL_SIZE + GAP + BAR_WIDTH

-- Labels built once: no string formatting while drawing.
local PERCENT = {}
for i = 0, 100 do PERCENT[i] = tostring(i) end
local MAX_DEGREES = 1800
local DEGREES = {}
for i = -MAX_DEGREES, MAX_DEGREES do DEGREES[i] = i .. "\194\176" end

-- Reused vectors: no per-frame vec2 allocations while drawing.
local p1 = vec2()
local p2 = vec2()

local function drawDial(cx, cy, r, steerDeg)
    p1:set(cx, cy)
    ui.drawCircle(p1, r, COLOR_BAR, RING_SEGMENTS, RING_WIDTH)
    -- Screen angles run clockwise from +x; 0 deg on the wheel is straight up.
    local a = rad(steerDeg) - HALF_PI
    local inner = r * 0.45
    p1:set(cx + cos(a) * inner, cy + sin(a) * inner)
    p2:set(cx + cos(a) * (r + RING_WIDTH / 2), cy + sin(a) * (r + RING_WIDTH / 2))
    ui.drawLine(p1, p2, COLOR_STEER, MARKER_WIDTH)
    local d = floor(steerDeg + 0.5)
    d = max(-MAX_DEGREES, min(MAX_DEGREES, d))
    drawText(DEGREES[d], FONT, cx, cy, r, COLOR_TEXT)
end

local function drawBar(x, top, bottom, ffb, clipping)
    local value = min(1, abs(ffb))
    local color = clipping and COLOR_CLIP or COLOR_FFB
    p1:set(x, top)
    p2:set(x + BAR_WIDTH, bottom)
    ui.drawRectFilled(p1, p2, COLOR_BAR)
    p1:set(x, bottom - value * (bottom - top))
    ui.drawRectFilled(p1, p2, color)
    local label = clipping and "CLIP" or PERCENT[floor(value * 100 + 0.5)]
    drawText(label, FONT, x + BAR_WIDTH / 2, top - SteerGauges.LABEL_HEIGHT / 2,
        BAR_WIDTH + GAP, clipping and COLOR_CLIP or COLOR_TEXT)
end

--- Draws the dial and the FFB bar.
-- @param live table Current values: steerDeg, ffb (signed), clipping
-- @param rect table Layout: gaugesX, y0, y1 (plot span)
-- @param view table showSteer, showFfb
function SteerGauges.draw(live, rect, view)
    local x, top, bottom = rect.gaugesX, rect.y0, rect.y1
    local r = min(DIAL_SIZE, bottom - top) / 2 - RING_WIDTH
    if view.showSteer and r > 4 then
        drawDial(x + DIAL_SIZE / 2, (top + bottom) / 2, r, live.steerDeg)
    end
    local barX = x + DIAL_SIZE + GAP
    if view.showFfb then
        drawBar(barX, top, bottom, live.ffb, live.clipping)
        return
    end
    drawText("FFB", FONT, barX + BAR_WIDTH / 2, top - SteerGauges.LABEL_HEIGHT / 2, BAR_WIDTH + GAP, COLOR_DIM)
end

return SteerGauges
