-- app/NoMoneyshift/src/ui/steer_colors.lua
-- Presentation module: colours of the steering / FFB window. Background,
-- plot, grid and text match the pedal window.

local PedalColors = require("src.ui.pedal_colors")

return {
    BACKGROUND = PedalColors.BACKGROUND,
    PLOT = PedalColors.PLOT,
    GRID = PedalColors.GRID,
    BAR = PedalColors.BAR,
    TEXT = PedalColors.TEXT,
    DIM = PedalColors.DIM,
    STEER = rgbm(0.3, 0.75, 1, 1),
    FFB = rgbm(1, 0.8, 0.2, 1),
    -- FFB saturated (line segments, bar, CLIP label).
    CLIP = rgbm(0.95, 0.15, 0.15, 1),
}
