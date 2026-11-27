-- app/NoMoneyshift/src/ui/g_graph.lua
-- Presentation module: spider (radar) graph of the max g-force envelope.
-- Spokes run from the centre, rings mark every GEnvelope.SCALE_STEP below the
-- current scale and the outer ring the scale itself, the recorded maxima form
-- a filled polygon and a dot shows the live (smoothed) g. Labels are
-- formatted only when a record or the scale changes.
--
-- Like the HUD, the graph draws no background of its own: the window is
-- FADING (see manifest.ini), so its background and title bar show only on
-- hover, and the text gets a dark outline to stay readable over the track.

local Primitives = require("src.ui.primitives")
local GEnvelope = require("src.core.g_envelope")

local drawText = Primitives.text
local beginOutline = Primitives.beginOutline
local endOutline = Primitives.endOutline
local SCALE_STEP = GEnvelope.SCALE_STEP
local sin, cos, floor, min = math.sin, math.cos, math.floor, math.min

local GGraph = {}

local TITLE_BAR_HEIGHT = 22
-- Room outside the outer ring for the per-spoke max labels.
local MARGIN = 30
local FONT = 11
local LABEL_HALF_WIDTH = 24
local ENVELOPE_WIDTH = 2
local DOT_RADIUS = 4
local BUTTON_WIDTH = 56
local BUTTON_HEIGHT = 18

-- Inner rings closer than this to the outer ring are skipped.
local RING_EPSILON = 0.05

local COLOR_GRID = rgbm(1, 1, 1, 0.12)
local COLOR_FRAME = rgbm(1, 1, 1, 0.4)
local COLOR_TEXT = rgbm(1, 1, 1, 0.85)
local COLOR_DIM = rgbm(1, 1, 1, 0.5)
local COLOR_FILL = rgbm(0.2, 0.55, 1, 0.25)
local COLOR_ENVELOPE = rgbm(0.2, 0.55, 1, 1)
local COLOR_DOT = rgbm(1, 0.85, 0.2, 1)

-- Reused vectors: no per-frame vec2 allocations while drawing.
local centre = vec2()
local p1 = vec2()
local p2 = vec2()
local buttonPos = vec2()
local buttonSize = vec2(BUTTON_WIDTH, BUTTON_HEIGHT)

-- Unit spoke directions in screen space (spoke 1 up, clockwise).
local dirX, dirY, dirsFor = {}, {}, 0
-- Label caches: ring labels by ring number, spoke labels by spoke index.
local ringLabels = {}
local spokeLabels, spokeCenti = {}, {}
local peakLabel, scaleLabel, labelsVersion, labelsFor = "", "", -1, nil

local cx, cy, radius = 0, 0, 0

local function buildDirections(n)
    dirsFor = n
    for i = 1, n do
        local angle = (i - 1) * 2 * math.pi / n
        dirX[i], dirY[i] = sin(angle), -cos(angle)
    end
end

local function ringLabel(k)
    local label = ringLabels[k]
    if label then return label end
    label = string.format("%.1f", k * SCALE_STEP)
    ringLabels[k] = label
    return label
end

local function refreshLabels(env)
    labelsVersion, labelsFor = env.version, env
    peakLabel = env.peak > 0 and string.format("Peak %.2f g", env.peak) or ""
    scaleLabel = string.format("%.1f", env.scale)
    for i = 1, env.n do
        local centi = floor(env.max[i] * 100 + 0.5)
        if spokeCenti[i] ~= centi then
            spokeCenti[i] = centi
            spokeLabels[i] = centi > 0 and string.format("%.2f", centi / 100) or ""
        end
    end
end

-- Spider ring: the polygon through every spoke at g on the current scale.
local function drawRing(env, g, color)
    local r = radius * g / env.scale
    ui.pathClear()
    for i = 1, env.n do
        p1:set(cx + dirX[i] * r, cy + dirY[i] * r)
        ui.pathLineTo(p1)
    end
    ui.pathStroke(color, true, 1)
end

local function drawRingLabel(label, r)
    drawText(label, FONT, cx + 2, cy - r + FONT * 0.6, LABEL_HALF_WIDTH, COLOR_DIM, ui.Alignment.Start)
end

local function drawGrid(env)
    local scale = env.scale
    local k = 1
    while k * SCALE_STEP < scale - RING_EPSILON do
        drawRing(env, k * SCALE_STEP, COLOR_GRID)
        drawRingLabel(ringLabel(k), radius * k * SCALE_STEP / scale)
        k = k + 1
    end
    drawRing(env, scale, COLOR_FRAME)
    drawRingLabel(scaleLabel, radius)
    for i = 1, env.n do
        p1:set(cx + dirX[i] * radius, cy + dirY[i] * radius)
        ui.drawLine(centre, p1, COLOR_GRID, 1)
    end
end

-- Fan of triangles from the centre: correct for the star-shaped (possibly
-- concave) envelope, unlike a convex fill.
local function drawEnvelope(env)
    local n, max, scale = env.n, env.max, env.scale
    for i = 1, n do
        local j = i % n + 1
        local ri, rj = radius * max[i] / scale, radius * max[j] / scale
        p1:set(cx + dirX[i] * ri, cy + dirY[i] * ri)
        p2:set(cx + dirX[j] * rj, cy + dirY[j] * rj)
        ui.drawTriangleFilled(centre, p1, p2, COLOR_FILL)
        ui.drawLine(p1, p2, COLOR_ENVELOPE, ENVELOPE_WIDTH)
    end
end

local function drawSpokeLabels(env)
    local r = radius + MARGIN / 2
    for i = 1, env.n do
        drawText(spokeLabels[i], FONT, cx + dirX[i] * r, cy + dirY[i] * r, LABEL_HALF_WIDTH, COLOR_TEXT)
    end
end

-- Live g, clamped to the outer ring.
local function drawDot(env, screenX, screenY)
    local scale = env.scale
    local x = math.max(-scale, min(scale, screenX))
    local y = math.max(-scale, min(scale, screenY))
    p1:set(cx + radius * x / scale, cy - radius * y / scale)
    ui.drawCircleFilled(p1, DOT_RADIUS, COLOR_DOT, 12)
end

-- @return boolean True when the hover-only Reset button was clicked
local function resetButton(size)
    if not ui.windowHovered(ui.HoveredFlags.AllowWhenBlockedByActiveItem) then return false end
    buttonPos:set(size.x - BUTTON_WIDTH - 6, size.y - BUTTON_HEIGHT - 6)
    ui.setCursor(buttonPos)
    return ui.button("Reset", buttonSize)
end

--- Renders the spider graph, scaled to the current window size.
-- @param env table From GEnvelope.new
-- @param screenX number Live lateral g, positive drawn to the right
-- @param screenY number Live longitudinal g, positive drawn up
-- @return boolean True when Reset was clicked
function GGraph.draw(env, screenX, screenY)
    local size = ui.windowSize()
    if dirsFor ~= env.n then buildDirections(env.n) end
    if labelsFor ~= env or labelsVersion ~= env.version then refreshLabels(env) end
    local plotTop = TITLE_BAR_HEIGHT
    cx, cy = size.x / 2, plotTop + (size.y - plotTop) / 2
    radius = min(size.x, size.y - plotTop) / 2 - MARGIN
    centre:set(cx, cy)
    -- One outline pass around grid, envelope and text, as in the HUD.
    beginOutline()
    if radius > 10 then
        drawGrid(env)
        drawEnvelope(env)
        drawSpokeLabels(env)
        drawDot(env, screenX, screenY)
    end
    drawText(peakLabel, FONT, 6, plotTop + FONT, size.x / 2, COLOR_TEXT, ui.Alignment.Start)    endOutline()
    return resetButton(size)
end

return GGraph
