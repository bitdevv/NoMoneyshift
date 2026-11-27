-- app/NoMoneyshift/src/core/shift_throttle.lua
-- Pure domain module: lifts the throttle for the duration of an automated
-- upshift (the car's own CHANGE_UP_TIME). Easing off while the gearbox swaps
-- gears keeps the engine from flaring and the next gear from slamming in.
-- No ui.* / ac.* calls here by design.

local ShiftThrottle = {}

--- @return table Fresh state
function ShiftThrottle.new()
    return { remaining = 0.0, gas = 0.0 }
end

--- Starts a lift. Ignored without a positive duration.
-- @param s table From ShiftThrottle.new
-- @param seconds number|nil Shift duration (nil / 0 = nothing to lift for)
-- @param gas number Driver throttle (0..1) at the moment of the request
function ShiftThrottle.start(s, seconds, gas)
    if not seconds or seconds <= 0 then return end
    s.remaining, s.gas = seconds, gas
end

--- Ends any lift in progress.
function ShiftThrottle.cancel(s)
    s.remaining = 0.0
end

--- Advances one frame.
-- @param s table From ShiftThrottle.new
-- @param dt number Frame time in seconds
-- @param keep number Fraction of the driver throttle kept during the lift (0..1)
-- @return number|nil Throttle to apply, nil when no lift is active
function ShiftThrottle.step(s, dt, keep)
    if s.remaining <= 0 then return nil end
    s.remaining = s.remaining - dt
    return s.gas * keep
end

return ShiftThrottle
