-- app/NoMoneyshift/src/core/shift_points.lua
-- Pure domain module: acceleration-optimal shift points from the torque
-- curve and gear ratios. No ui.* / ac.* calls here by design.
--
-- Wheel force in gear g at engine rpm r is proportional to T(r) * ratio[g]
-- (final drive and tyre radius are common to all gears and cancel out).
-- Upshift from g when the next gear, at the same road speed, gives more
-- wheel force; if it never does before the limiter, shift at the limiter.
-- Downshift into g-1 is optimal below the speed of g-1's upshift point,
-- and safe whenever the resulting rpm in g-1 stays below the safe rev
-- ceiling (a fraction of the limiter).

local TorqueCurve = require("src.core.torque_curve")

local torqueAt = TorqueCurve.at

local ShiftPoints = {}

local SCAN_STEP_RPM = 5
-- Downshift only when clearly below the crossover, so the cue does not
-- flicker and the lower gear has headroom before its own upshift point.
local DOWNSHIFT_MARGIN = 0.97
-- Highest post-downshift rpm considered safe, as a fraction of the limiter.
local DEFAULT_SAFE_REV_FRACTION = 0.95

ShiftPoints.UP = "up"
ShiftPoints.DOWN = "down"
ShiftPoints.DOWN_SAFE = "downSafe"

local function upshiftRpm(curve, ratio, nextRatio, maxRpm, minRpm)
    local step = nextRatio / ratio
    local rpm = maxRpm
    while rpm >= minRpm do
        if torqueAt(curve, rpm) * ratio >= torqueAt(curve, rpm * step) * nextRatio then
            return rpm
        end
        rpm = rpm - SCAN_STEP_RPM
    end
    return minRpm
end

--- Computes upshift / downshift engine rpm for every forward gear.
-- @param curve table From TorqueCurve.new
-- @param ratios table Forward gear ratios, ratios[1] = 1st gear
-- @param limiter number Engine rpm limiter
-- @param safeRevFraction number|nil Safe post-downshift rpm as a fraction of limiter (default 0.95)
-- @param upshiftCeiling number|nil Highest upshift rpm as a fraction of limiter (default 1).
--   Below 1 keeps upshifts off the limiter itself, where the limiter cuts rpm back
--   and the revs bounce while an automated shift completes.
-- @return table|nil { up, down, safeDown = {[g] = rpm}, gearCount, limiter, safeRpm }, string|nil error
function ShiftPoints.compute(curve, ratios, limiter, safeRevFraction, upshiftCeiling)
    if type(curve) ~= "table" then return nil, "Missing torque curve" end
    if type(ratios) ~= "table" or #ratios < 1 then return nil, "Missing gear ratios" end
    if type(limiter) ~= "number" or limiter <= 0 then return nil, "Missing rpm limiter" end

    local count = #ratios
    local minRpm = math.min(TorqueCurve.minRpm(curve), limiter)
    local safeRpm = limiter * (safeRevFraction or DEFAULT_SAFE_REV_FRACTION)
    local up, down, safeDown = {}, {}, {}
    for g = 1, count - 1 do
        if ratios[g] <= 0 or ratios[g + 1] <= 0 then
            return nil, "Gear ratios must be positive"
        end
        up[g] = upshiftRpm(curve, ratios[g], ratios[g + 1], limiter * (upshiftCeiling or 1), minRpm)
    end
    for g = 2, count do
        local step = ratios[g] / ratios[g - 1]
        safeDown[g] = safeRpm * step
        -- Never call a downshift optimal if it would leave the safe range.
        down[g] = math.min(up[g - 1], safeRpm) * step
    end
    return { up = up, down = down, safeDown = safeDown, gearCount = count,
        limiter = limiter, safeRpm = safeRpm }
end

--- Live advice for the current gear and rpm.
-- @param points table From ShiftPoints.compute
-- @param gear integer Current gear (0 = neutral, -1 = reverse)
-- @param rpm number Current engine rpm
-- @return string|nil UP (higher gear accelerates harder), DOWN (lower gear
--   accelerates harder), DOWN_SAFE (lower gear stays in the safe rev range)
--   or nil to hold
function ShiftPoints.advise(points, gear, rpm)
    if not points or gear < 1 or gear > points.gearCount then return nil end
    local up = points.up[gear]
    if up and rpm >= up then return ShiftPoints.UP end
    local down = points.down[gear]
    if down and rpm <= down * DOWNSHIFT_MARGIN then return ShiftPoints.DOWN end
    local safeDown = points.safeDown[gear]
    if safeDown and rpm <= safeDown then return ShiftPoints.DOWN_SAFE end
    return nil
end

return ShiftPoints
