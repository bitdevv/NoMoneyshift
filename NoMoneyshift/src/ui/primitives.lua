-- app/NoMoneyshift/src/ui/primitives.lua
-- Presentation module: centred text, arrows and the dark outline that keeps
-- them readable over bright sky.
--
-- The outline is one GPU pass (ui.beginOutline / ui.endOutline) around
-- everything drawn in between, instead of drawing each label several times.

local Primitives = {}

local COLOR_OUTLINE = rgbm(0, 0, 0, 0.6)
local OUTLINE_SCALE = 1

-- Reused vectors: no per-frame vec2 allocations while drawing.
local p1 = vec2()
local p2 = vec2()
local p3 = vec2()
local textMin = vec2()
local textMax = vec2()

--- Starts collecting text and arrows for the shared outline.
function Primitives.beginOutline()
    ui.beginOutline()
end

--- Draws the outline around everything since Primitives.beginOutline.
function Primitives.endOutline()
    ui.endOutline(COLOR_OUTLINE, OUTLINE_SCALE)
end

--- Text in a clip rect centred on (x, y), centred horizontally by default.
-- @param text string
-- @param size number Font size in px
-- @param x number
-- @param y number
-- @param halfWidth number Half width of the clip rect
-- @param color rgbm
-- @param align ui.Alignment|nil Horizontal alignment in the rect (default centre)
function Primitives.text(text, size, x, y, halfWidth, color, align)
    textMin:set(x - halfWidth, y - size)
    textMax:set(x + halfWidth, y + size)
    ui.dwriteDrawTextClipped(text, size, textMin, textMax, align or ui.Alignment.Center, ui.Alignment.Center, false, color)
end

--- Filled triangle pointing up (dir = -1) or down (dir = 1).
-- @param x number Centre x
-- @param y number Centre y
-- @param half number Half size in px
-- @param dir number -1 up, 1 down
-- @param color rgbm
function Primitives.arrow(x, y, half, dir, color)
    p1:set(x, y + dir * half)
    p2:set(x - half, y - dir * half)
    p3:set(x + half, y - dir * half)
    ui.drawTriangleFilled(p1, p2, p3, color)
end

return Primitives
