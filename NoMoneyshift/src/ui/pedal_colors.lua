-- app/NoMoneyshift/src/ui/pedal_colors.lua
-- Presentation module: colours shared by the pedal trace and pedal bars.

return {
    BACKGROUND = rgbm(0, 0, 0, 0.45),
    PLOT = rgbm(0, 0, 0, 0.35),
    GRID = rgbm(1, 1, 1, 0.1),
    LANE = rgbm(1, 1, 1, 0.07),
    BAR = rgbm(1, 1, 1, 0.12),
    TEXT = rgbm(1, 1, 1, 0.9),
    DIM = rgbm(1, 1, 1, 0.35),
    GAS = rgbm(0.2, 0.85, 0.25, 1),
    BRAKE = rgbm(0.95, 0.15, 0.15, 1),
    CLUTCH = rgbm(0.3, 0.6, 1, 1),
    HANDBRAKE = rgbm(0.85, 0.85, 0.85, 1),
    -- ABS acting (brake line, brake bar, ABS lane).
    ABS = rgbm(1, 0.7, 0.1, 1),
    -- Wheel lockups.
    LOCK = rgbm(1, 0.3, 0.9, 1),
}
