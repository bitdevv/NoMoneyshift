-- app/NoMoneyshift/src/ui/hover_controls.lua
-- Presentation module: quick controls shown only while the mouse is over the
-- window (like the fading title bar): the auto shift toggle in the
-- bottom-left corner and a lap time / average reset under the lap time.

local HoverControls = {}

-- Approximate ImGui checkbox height, used to sit it on the bottom edge.
local CHECKBOX_HEIGHT = 22
local BUTTON_WIDTH = 80
local BUTTON_HEIGHT = 36
-- Gap between the lap time readout and the reset button.
local BUTTON_GAP = 4

local cursor = vec2()
local buttonSize = vec2(BUTTON_WIDTH, BUTTON_HEIGHT)
-- Label centred both ways; no frame padding so the short button cannot push
-- the text off-centre.
local textCentered = vec2(0.5, 0.5)
local noPadding = vec2(0, 0)

-- @return boolean True when the button was clicked
local function resetButton(right, top)
    cursor:set(right - BUTTON_WIDTH, top + BUTTON_GAP)
    ui.setCursor(cursor)
    ui.pushStyleVar(ui.StyleVar.ButtonTextAlign, textCentered)
    ui.pushStyleVar(ui.StyleVar.FramePadding, noPadding)
    local clicked = ui.button("Reset", buttonSize)
    ui.popStyleVar(2)
    return clicked
end

--- Draws the hover-only controls.
-- @param autoShiftOn boolean Current auto shift setting
-- @param left number Left edge of the free area in px
-- @param bottom number Bottom edge of the free area in px
-- @param right number Right edge of the free area in px
-- @param resetTop number|nil Top of the reset button in px, nil hides it
-- @return boolean True when the auto shift toggle was clicked this frame
-- @return boolean True when the lap reset button was clicked this frame
function HoverControls.draw(autoShiftOn, left, bottom, right, resetTop)
    -- AllowWhenBlockedByActiveItem keeps the controls visible while pressed.
    if not ui.windowHovered(ui.HoveredFlags.AllowWhenBlockedByActiveItem) then return false, false end
    local reset = resetTop ~= nil and resetButton(right, resetTop)
    cursor:set(left, bottom - CHECKBOX_HEIGHT)
    ui.setCursor(cursor)
    return ui.checkbox("Auto shift", autoShiftOn), reset
end

return HoverControls
