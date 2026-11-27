-- app/NoMoneyshift/src/ui/dyno_hover.lua
-- Presentation module: dyno window controls shown only while the mouse is
-- over the window. Currently the slider for how long rpm must keep dropping
-- before a measured pull ends, in the row above the plot.

local DynoHover = {}

local SLIDER_WIDTH = 200
local SLIDER_HEIGHT = 20
local MIN_SECONDS = 0.1
local MAX_SECONDS = 3.0

local cursor = vec2()

--- Draws the hover-only controls centred at (centerX, centerY).
-- @param stopSeconds number Current pull stop time
-- @param centerX number
-- @param centerY number
-- @return number|nil New stop time when the slider moved this frame
function DynoHover.draw(stopSeconds, centerX, centerY)
    -- AllowWhenBlockedByActiveItem keeps the slider visible while it is dragged.
    if not ui.windowHovered(ui.HoveredFlags.AllowWhenBlockedByActiveItem) then return nil end
    cursor:set(centerX - SLIDER_WIDTH / 2, centerY - SLIDER_HEIGHT / 2)
    ui.setCursor(cursor)
    ui.setNextItemWidth(SLIDER_WIDTH)
    local value, changed = ui.slider("##dynoStop", stopSeconds, MIN_SECONDS, MAX_SECONDS, "Stop after rpm drops %.1f s")
    if changed then return value end
    return nil
end

return DynoHover
