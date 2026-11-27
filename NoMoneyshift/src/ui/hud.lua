-- app/NoMoneyshift/src/ui/hud.lua
-- Presentation module: arc tachometer, inner turbo ring, gear and shift cue via
-- CSP ImGui bindings. Every size is a fraction of the gauge radius, so the
-- window can be resized freely.

local Primitives = require("src.ui.primitives")
local CornerReadouts = require("src.ui.corner_readouts")
local HoverControls = require("src.ui.hover_controls")

local drawHoverControls = HoverControls.draw

local drawCentered = Primitives.text
local drawArrow = Primitives.arrow
local drawAverage = CornerReadouts.drawAverage
local drawLapTime = CornerReadouts.drawLapTime
local readoutBottom = CornerReadouts.bottom
local beginOutline = Primitives.beginOutline
local endOutline = Primitives.endOutline

local HUD = {}

-- Arcs span 270 degrees, open at the bottom (ImGui angles: 0 = right, clockwise).
local ARC_FROM = math.pi * 0.75
local ARC_SWEEP = math.pi * 1.5
-- Segments for a full 270-degree arc; partial arcs use their share of it.
local ARC_SEGMENTS = 64
local MIN_ARC_SEGMENTS = 4
local FLASH_HZ = 8
local KMH_TO_MPH = 0.621371

-- Layout as fractions of the outer gauge radius.
local TRACK_WIDTH = 0.08
local NEEDLE_WIDTH = 0.06
local MARKER_HALF = 0.075
local MARKER_WIDTH = 0.025
local BOOST_RADIUS = 0.8
local BOOST_WIDTH = 0.06
-- Text rows (y down from centre): gear flanked by shift arrows, speed below
-- it, a bottom row in the arc opening with rpm left, unit centre, boost
-- right, then an optional row below with the cue words. The lap average sits
-- in the window's top-left corner.
local GEAR_FONT, GEAR_Y = 0.82, -0.32
-- Shift arrows beside the gear: down on the left, up on the right.
local ARROW_X, ARROW_Y, ARROW_HALF = 0.37, -0.14, 0.13
local SPEED_FONT, SPEED_Y = 0.40, 0.35
local BOTTOM_Y, SIDE_X, SIDE_HALF = 0.72, 0.46, 0.3
local UNIT_FONT = 0.2
local RPM_FONT = 0.15
local BOOST_FONT = 0.15
local EXTRA_ROW_Y, EXTRA_ROW_STEP = 0.98, 0.16
local CUE_FONT = 0.11
local MESSAGE_FONT = 0.1
-- Empty space (px) between the gauge's outermost pixel and the window edge.
local WINDOW_MARGIN = 8
-- Title bar (shown on hover) overlaps the top of the drawing area.
local TITLE_BAR_HEIGHT = 22
-- How far below the centre the gauge reaches without the cue row, as a
-- fraction of r; the cue row adds EXTRA_ROW_STEP.
local BASE_BOTTOM_REACH = 0.89

-- Gray backing behind the rev arc, BACKING_PAD px beyond it on all sides, so
-- the gauge stays readable over bright scenery.
local BACKING_PAD = 4
local COLOR_BACKING = rgbm(0.25, 0.25, 0.25, 0.5)
local COLOR_TRACK = rgbm(1, 1, 1, 0.12)
local COLOR_BAND = rgbm(0.2, 0.85, 0.35, 0.35)
local COLOR_REDZONE = rgbm(0.9, 0.15, 0.15, 0.6)
local COLOR_NEEDLE = rgbm(1, 1, 1, 0.9)
local COLOR_UP = rgbm(0.2, 0.95, 0.4, 1)
local COLOR_DOWN = rgbm(1, 0.65, 0.1, 1)
local COLOR_SAFE = rgbm(0.3, 0.65, 1, 1)
local COLOR_BOOST = rgbm(1, 0.38, 0.15, 1)
local COLOR_TEXT = rgbm(1, 1, 1, 1)
local COLOR_DIM = rgbm(1, 1, 1, 0.8)

-- Reused vectors: no per-frame vec2 allocations while drawing.
local center = vec2()
local p1 = vec2()
local p2 = vec2()

local gearLabels = { [0] = "N", [-1] = "R" }
local rpmLabel, lastRpmStep = "0", -1
local speedLabel, lastSpeedStep = "0", -1
-- Top and right edge of the free area below the title bar, set each frame
-- in HUD.draw (corner readouts).
local cornerTop, cornerRight = 0, 0
local boostLabel, lastBoostStep = "0.00", -1
local flashTime = 0

local function angleOf(fraction)
    return ARC_FROM + ARC_SWEEP * math.max(0, math.min(1, fraction))
end

-- Segment count follows the share of the full sweep an arc covers, so short
-- arcs (red zone, band, low rpm) are not tessellated as finely as full ones.
local function strokeArc(radius, fromFraction, toFraction, color, width)
    if toFraction <= fromFraction then return end
    local from, to = math.max(0, fromFraction), math.min(1, toFraction)
    local segments = math.max(MIN_ARC_SEGMENTS, math.ceil(ARC_SEGMENTS * (to - from)))
    ui.pathClear()
    ui.pathArcTo(center, radius, angleOf(from), angleOf(to), segments)
    ui.pathStroke(color, false, width)
end

-- Full-sweep backing, extended past both arc ends by the same padding.
local function drawBacking(radius, width)
    local pad = BACKING_PAD / radius
    ui.pathClear()
    ui.pathArcTo(center, radius, ARC_FROM - pad, ARC_FROM + ARC_SWEEP + pad, ARC_SEGMENTS)
    ui.pathStroke(COLOR_BACKING, false, width + BACKING_PAD * 2)
end

local function radialLine(fraction, rIn, rOut, color, width)
    local a = angleOf(fraction)
    local c, s = math.cos(a), math.sin(a)
    p1:set(center.x + c * rIn, center.y + s * rIn)
    p2:set(center.x + c * rOut, center.y + s * rOut)
    ui.drawLine(p1, p2, color, width)
end

-- Optimal shifts flash; a merely safe downshift is shown steady.
local function cueColor(advice, flashOn)
    if advice == "up" then return flashOn and COLOR_UP or COLOR_NEEDLE end
    if advice == "down" then return flashOn and COLOR_DOWN or COLOR_NEEDLE end
    if advice == "downSafe" then return COLOR_SAFE end
    return COLOR_NEEDLE
end

local function gearText(gear)
    local l = gearLabels[gear]
    if not l then
        l = gear < 0 and "R" or tostring(gear)
        gearLabels[gear] = l
    end
    return l
end

local function drawMarker(rpm, maxRpm, r, color)
    if not rpm then return end
    radialLine(rpm / maxRpm, r * (1 - MARKER_HALF), r * (1 + MARKER_HALF), color, r * MARKER_WIDTH)
end

local function drawTach(car, points, r, maxRpm, advice, flashOn)
    local limiter = points and points.limiter or car.rpmLimiter
    local width = r * TRACK_WIDTH
    drawBacking(r, width)
    strokeArc(r, 0, 1, COLOR_TRACK, width)
    strokeArc(r, limiter / maxRpm, 1, COLOR_REDZONE, width)

    local gear = car.gear
    local up = points and points.up[gear]
    local down = points and points.down[gear]
    if up or down then
        strokeArc(r, (down or 0) / maxRpm, (up or limiter) / maxRpm, COLOR_BAND, width)
    end

    strokeArc(r, 0, car.rpm / maxRpm, cueColor(advice, flashOn), r * NEEDLE_WIDTH)
    drawMarker(up, maxRpm, r, COLOR_UP)
    drawMarker(points and points.safeDown[gear], maxRpm, r, COLOR_SAFE)
    drawMarker(down, maxRpm, r, COLOR_DOWN)
end

-- Inner ring, same sweep as the tachometer; turbo cars only (no own backing).
local function drawBoostRing(car, r, boostMax)
    local boost = math.max(0, car.turboBoost or 0)
    local ringR = r * BOOST_RADIUS
    strokeArc(ringR, 0, 1, COLOR_TRACK, r * BOOST_WIDTH)
    strokeArc(ringR, 0, boost / boostMax, COLOR_BOOST, r * BOOST_WIDTH)
end

local function drawBoostValue(car, r)
    local boost = math.max(0, car.turboBoost or 0)
    local step = math.floor(boost * 100 + 0.5)
    if step ~= lastBoostStep then
        lastBoostStep = step
        boostLabel = string.format("%.2f", step / 100)
    end
    drawCentered(boostLabel, r * BOOST_FONT, center.x + r * SIDE_X, center.y + r * BOTTOM_Y, r * SIDE_HALF, COLOR_BOOST)
end

local function drawCue(r, advice, cueY)
    if advice == "up" then
        drawCentered("SHIFT UP", r * CUE_FONT, center.x, cueY, r, COLOR_UP)
    elseif advice == "down" then
        drawCentered("SHIFT DOWN", r * CUE_FONT, center.x, cueY, r, COLOR_DOWN)
    elseif advice == "downSafe" then
        drawCentered("DOWN OK", r * CUE_FONT, center.x, cueY, r, COLOR_SAFE)
    end
end

-- Glanceable cue: arrow beside the gear, left for down, right for up.
local function drawArrows(r, advice, flashOn)
    if not advice then return end
    local y = center.y + r * ARROW_Y
    local color = cueColor(advice, flashOn)
    if advice == "up" then
        drawArrow(center.x + r * ARROW_X, y, r * ARROW_HALF, -1, color)
    else
        drawArrow(center.x - r * ARROW_X, y, r * ARROW_HALF, 1, color)
    end
end

local function drawRpm(car, r, y)
    local step = math.floor(car.rpm / 10)
    if step ~= lastRpmStep then
        lastRpmStep = step
        rpmLabel = string.format("%d", step * 10)
    end
    drawCentered(rpmLabel, r * RPM_FONT, center.x - r * SIDE_X, y, r * SIDE_HALF, COLOR_DIM)
end

-- Optional row below the bottom row: status message or cue text.
local function drawExtraRow(view, r)
    local y = center.y + r * EXTRA_ROW_Y
    if view.message then
        drawCentered(view.message, r * MESSAGE_FONT, center.x, y, r, COLOR_DOWN)
    else
        drawCue(r, view.advice, y)
    end
end

local function extraRowCount(settings)
    return settings.showCueText and 1 or 0
end

local function drawReadout(car, r, view, flashOn, settings)
    local advice = view.advice
    local gearColor = COLOR_TEXT
    if advice then gearColor = cueColor(advice, flashOn) end
    drawCentered(gearText(car.gear), r * GEAR_FONT, center.x, center.y + r * GEAR_Y, r, gearColor)
    drawArrows(r, advice, flashOn)

    local speedFactor = settings.useMph and KMH_TO_MPH or 1
    if settings.showCueText or view.message then drawExtraRow(view, r) end
    if settings.showAvgSpeed then drawAverage(view.avgKmh, settings.useMph, r, WINDOW_MARGIN, cornerTop) end
    if settings.showLapTime then drawLapTime(view.lapTimeMs, r, cornerRight, cornerTop) end
    local speed = math.floor(car.speedKmh * speedFactor + 0.5)
    if speed ~= lastSpeedStep then
        lastSpeedStep = speed
        speedLabel = string.format("%d", speed)
    end
    drawCentered(speedLabel, r * SPEED_FONT, center.x, center.y + r * SPEED_Y, r, COLOR_TEXT)

    local bottomY = center.y + r * BOTTOM_Y
    if settings.showUnit then
        drawCentered(settings.useMph and "mph" or "kmh", r * UNIT_FONT, center.x, bottomY, r * SIDE_HALF, COLOR_DIM)
    end
    if settings.showRpm then drawRpm(car, r, bottomY) end
end

--- Renders the tachometer window, scaled to the current window size.
-- @param dt number Frame delta (drives the cue flash)
-- @param car table Live car state (rpm, gear, speedKmh, rpmLimiter, turboBoost)
-- @param view table points (ShiftPoints.compute or nil), advice ("up" /
--   "down" / "downSafe" / nil), message (status when car data failed or nil),
--   boostMax (turbo ring full scale, 0 hides it), avgKmh (lap average or nil),
--   lapTimeMs (lap time since lap start or the last reset)
-- @param settings table User settings (useMph, showCueText, showTurbo, flashCues,
--   showRpm, showBoostValue, showUnit, showAvgSpeed, showLapTime, autoShift)
-- @return boolean True when the hover-only auto shift toggle was clicked
-- @return boolean True when the hover-only lap reset (under the lap time) was clicked
function HUD.draw(dt, car, view, settings)
    flashTime = (flashTime + dt) % 1
    local flashOn = not settings.flashCues or math.floor(flashTime * FLASH_HZ) % 2 == 0

    local size = ui.windowSize()
    -- Outermost extent is the shift markers (r * (1 + MARKER_HALF)) or the
    -- backing (r * (1 + TRACK_WIDTH / 2) + BACKING_PAD), whichever is larger.
    local outer = 1 + math.max(MARKER_HALF, TRACK_WIDTH / 2)
    local top = TITLE_BAR_HEIGHT + WINDOW_MARGIN
    cornerTop, cornerRight = top, size.x - WINDOW_MARGIN
    local availH = size.y - top - WINDOW_MARGIN
    local rH = (size.x / 2 - WINDOW_MARGIN - BACKING_PAD) / outer
    local bottomReach = BASE_BOTTOM_REACH + extraRowCount(settings) * EXTRA_ROW_STEP
    local rV = (availH - BACKING_PAD) / (outer + bottomReach)
    local r = math.max(10, math.min(rH, rV))
    -- Centre the gauge's real height (top ring to bottom text) in the free area.
    local gaugeH = r * (outer + bottomReach) + BACKING_PAD
    center:set(size.x / 2, top + (availH - gaugeH) / 2 + r * outer + BACKING_PAD)
    local points = view.points
    local limiter = points and points.limiter or car.rpmLimiter
    local maxRpm = math.max(1000, math.ceil(limiter / 1000) * 1000)

    drawTach(car, points, r, maxRpm, view.advice, flashOn)
    local boostMax = view.boostMax
    local turbo = settings.showTurbo and boostMax and boostMax > 0
    if turbo then drawBoostRing(car, r, boostMax) end

    -- All text and arrows share one outline pass.
    beginOutline()
    drawReadout(car, r, view, flashOn, settings)
    if turbo and settings.showBoostValue then drawBoostValue(car, r) end
    endOutline()

    local resetTop = (settings.showLapTime or settings.showAvgSpeed) and readoutBottom(r, cornerTop) or nil
    return drawHoverControls(settings.autoShift, WINDOW_MARGIN, size.y, cornerRight, resetTop)
end

return HUD
