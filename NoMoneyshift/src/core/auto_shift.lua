-- app/NoMoneyshift/src/core/auto_shift.lua
-- Pure domain module: decides when the app shifts gears for the driver,
-- driven by ShiftPoints advice. No ui.* / ac.* calls here by design.
--
-- Upshift on the optimal-upshift cue, but only under throttle (no upshift
-- while braking from high rpm). Downshift only on the optimal-downshift cue,
-- never on a merely safe one. After a shift request, wait for the gear to
-- actually change (or time out), then hold off briefly so one cue can never
-- produce a double shift.
--
-- Upshifts are requested slightly early: rpm keeps rising while the gearbox
-- reacts, so the request fires when the rpm predicted `leadSeconds` ahead
-- reaches the upshift point (stops the revs bouncing on the limiter).
--
-- Never shifts while the clutch is disengaged: with the pedal pressed the
-- engine revs freely, so rpm says nothing about road speed.
--
-- Road speed guards against wheelspin and lockups. `roadRpm` is the rpm the
-- engine would have at the current road speed in this gear. Upshifts use
-- min(rpm, roadRpm * (1 + SLIP_TOLERANCE)): normal slip under power behaves
-- as before, but spinning tyres cannot fake the shift point. Downshifts use
-- max(rpm, roadRpm): locked wheels cannot trigger an over-revving downshift.

local ShiftPoints = require("src.core.shift_points")

local UP, DOWN = ShiftPoints.UP, ShiftPoints.DOWN
local advise = ShiftPoints.advise

local AutoShift = {}

local MIN_UPSHIFT_GAS = 0.5
local COOLDOWN_SECONDS = 0.35
local PENDING_TIMEOUT_SECONDS = 0.6
local DEFAULT_LEAD_SECONDS = 0.1
-- Clutch value (1 = fully engaged, 0 = pedal fully pressed) needed to shift.
local MIN_CLUTCH_ENGAGED = 0.95
-- Engine rpm may exceed road-speed rpm by this much (tyre slip under power)
-- before it stops counting towards an upshift.
local SLIP_TOLERANCE = 0.1
-- Rpm rate low-pass filter speed (1/s): smooths frame-to-frame noise.
local RATE_SMOOTHING = 15

--- @return table Fresh decision state
function AutoShift.new()
    return { cooldown = 0.0, pendingFrom = nil, pendingTime = 0.0,
        lastGear = nil, lastRpm = nil, rpmRate = 0.0 }
end

-- Smoothed rpm rise rate; restarts after a gear change (rpm jumps there).
local function trackRate(s, gear, rpm, dt)
    if s.lastGear ~= gear or not s.lastRpm or dt <= 0 then
        s.rpmRate = 0.0
    else
        local raw = (rpm - s.lastRpm) / dt
        s.rpmRate = s.rpmRate + (raw - s.rpmRate) * math.min(1, dt * RATE_SMOOTHING)
    end
    s.lastGear, s.lastRpm = gear, rpm
end

-- True while a previous request is still waiting for the gearbox.
local function waiting(s, gear, dt)
    if s.pendingFrom == nil then return false end
    if gear ~= s.pendingFrom then
        s.pendingFrom = nil
        s.cooldown = COOLDOWN_SECONDS
        return true
    end
    s.pendingTime = s.pendingTime - dt
    if s.pendingTime <= 0 then s.pendingFrom = nil end
    return true
end

local function command(s, points, gear, upRpm, downRpm, gas, leadSeconds)
    local predicted = upRpm + math.max(0, s.rpmRate) * leadSeconds
    if gas >= MIN_UPSHIFT_GAS and advise(points, gear, predicted) == UP then return UP end
    if advise(points, gear, downRpm) == DOWN then return DOWN end
    return nil
end

--- Engine rpm matching a road speed in a gear (no tyre slip).
-- @param speedKmh number Road speed
-- @param gearRatio number Ratio of the gear
-- @param finalRatio number Final drive ratio
-- @param tyreRadius number Driven tyre radius in metres
-- @return number|nil Rpm, nil when any input is missing
function AutoShift.roadRpm(speedKmh, gearRatio, finalRatio, tyreRadius)
    if not gearRatio or not finalRatio or not tyreRadius then return nil end
    if gearRatio <= 0 or finalRatio <= 0 or tyreRadius <= 0 then return nil end
    return (speedKmh / 3.6) / tyreRadius * gearRatio * finalRatio * 60 / (2 * math.pi)
end

-- Rpm values the decisions use: road speed caps upshifts (wheelspin) and
-- floors downshifts (lockups); without road speed, plain engine rpm.
local function decisionRpm(input)
    local rpm, road = input.rpm, input.roadRpm
    if not road then return rpm, rpm end
    return math.min(rpm, road * (1 + SLIP_TOLERANCE)), math.max(rpm, road)
end

--- Advances one frame and returns the shift to request now, if any.
-- @param s table From AutoShift.new
-- @param points table|nil From ShiftPoints.compute
-- @param input table Live inputs: gear (0 = neutral, -1 = reverse), rpm,
--   gas (0..1), clutch (1 = engaged, 0 = pedal pressed), roadRpm (optional,
--   from AutoShift.roadRpm; nil falls back to engine rpm only)
-- @param dt number Frame time in seconds
-- @param leadSeconds number|nil How far ahead rising rpm is predicted for upshifts (default 0.1)
-- @return string|nil ShiftPoints.UP, ShiftPoints.DOWN or nil
function AutoShift.step(s, points, input, dt, leadSeconds)
    local gear = input.gear
    local upRpm, downRpm = decisionRpm(input)
    s.cooldown = math.max(0, s.cooldown - dt)
    trackRate(s, gear, upRpm, dt)
    if waiting(s, gear, dt) or s.cooldown > 0 or gear < 1 then return nil end
    if (input.clutch or 1) < MIN_CLUTCH_ENGAGED then return nil end
    local cmd = command(s, points, gear, upRpm, downRpm, input.gas or 0, leadSeconds or DEFAULT_LEAD_SECONDS)
    if cmd then
        s.pendingFrom = gear
        s.pendingTime = PENDING_TIMEOUT_SECONDS
    end
    return cmd
end

return AutoShift
