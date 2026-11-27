-- app/NoMoneyshift/src/core/dyno_curve.lua
-- Pure domain module: samples a TorqueCurve into dyno-sheet data (power and
-- torque per rpm in the chosen DynoUnits), their peaks and "nice" axis ticks.
-- Built once per car and unit choice, so the dyno window only draws
-- precomputed numbers. No ui.* / ac.* calls here by design.

local TorqueCurve = require("src.core.torque_curve")

local torqueAt = TorqueCurve.at

local DynoCurve = {}

local RPM_TO_RAD_PER_SEC = 2 * math.pi / 60
local DEFAULT_STEP_RPM = 50
local X_TICK_RPM = 500
local Y_TICKS_TARGET = 10

--- Rounds a raw tick spacing up to 1, 2, 2.5 or 5 times a power of ten.
-- @param raw number Desired spacing (> 0)
-- @return number
function DynoCurve.niceStep(raw)
    local mag = 10 ^ math.floor(math.log10(raw))
    local f = raw / mag
    if f <= 1 then return mag end
    if f <= 2 then return 2 * mag end
    if f <= 2.5 then return 2.5 * mag end
    if f <= 5 then return 5 * mag end
    return 10 * mag
end

local function sample(curve, fromRpm, toRpm, step, powerUnit, torqueUnit)
    local rpm, power, torque = {}, {}, {}
    local x = fromRpm
    while x < toRpm do
        rpm[#rpm + 1] = x
        x = x + step
    end
    rpm[#rpm + 1] = toRpm
    for i = 1, #rpm do
        local nm = torqueAt(curve, rpm[i])
        torque[i] = nm * torqueUnit.perNm
        power[i] = nm * rpm[i] * RPM_TO_RAD_PER_SEC * powerUnit.perWatt
    end
    return rpm, power, torque
end

local function peakIndex(values)
    local best = 1
    for i = 2, #values do
        if values[i] > values[best] then best = i end
    end
    return best
end

-- Shared value axis for both curves (the classic dyno sheet), padded to whole ticks.
local function valueAxis(power, torque, powerPeak, torquePeak)
    local hi = math.max(power[powerPeak], torque[torquePeak])
    local lo = hi
    for i = 1, #power do
        lo = math.min(lo, power[i], torque[i])
    end
    lo = math.max(0, lo)
    local step = DynoCurve.niceStep(math.max(1, (hi - lo) / Y_TICKS_TARGET))
    return math.floor(lo / step) * step, math.ceil(hi / step) * step, step
end

--- Samples the full-throttle curve from its first point up to the limiter.
-- @param curve table From TorqueCurve.new
-- @param limiter number Rev limiter rpm (upper end of the sheet)
-- @param powerUnit table From DynoUnits.power
-- @param torqueUnit table From DynoUnits.torque
-- @param stepRpm number|nil Sample spacing (default 50 rpm)
-- @return table|nil dyno { rpm, power, torque, n, peakPower, peakPowerRpm,
--   peakTorque, peakTorqueRpm, powerUnit, torqueUnit, xMin, xMax, xStep,
--   yMin, yMax, yStep }, string|nil error
function DynoCurve.build(curve, limiter, powerUnit, torqueUnit, stepRpm)
    local fromRpm = math.max(0, TorqueCurve.minRpm(curve))
    if not limiter or limiter <= fromRpm then
        return nil, "Dyno needs a rev limiter above the curve's first rpm"
    end
    local rpm, power, torque = sample(curve, fromRpm, limiter, stepRpm or DEFAULT_STEP_RPM, powerUnit, torqueUnit)
    local powerPeak, torquePeak = peakIndex(power), peakIndex(torque)
    local yMin, yMax, yStep = valueAxis(power, torque, powerPeak, torquePeak)
    return {
        rpm = rpm, power = power, torque = torque, n = #rpm,
        peakPower = power[powerPeak], peakPowerRpm = rpm[powerPeak],
        peakTorque = torque[torquePeak], peakTorqueRpm = rpm[torquePeak],
        powerUnit = powerUnit, torqueUnit = torqueUnit,
        xMin = math.floor(fromRpm / X_TICK_RPM) * X_TICK_RPM,
        xMax = math.ceil(limiter / X_TICK_RPM) * X_TICK_RPM,
        xStep = X_TICK_RPM,
        yMin = yMin, yMax = yMax, yStep = yStep,
    }
end

return DynoCurve
