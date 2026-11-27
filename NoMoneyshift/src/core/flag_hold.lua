-- app/NoMoneyshift/src/core/flag_hold.lua
-- Holds on/off flags for a short time after they were last set, so signals
-- that pulse (ABS releases and re-applies the brake many times a second; a
-- wheel hovering around the lockup threshold) read as one steady event
-- instead of flickering on and off.

local FlagHold = {}

-- Seconds a flag stays on after it was last seen set.
FlagHold.DEFAULT_SECONDS = 0.03

--- Creates a set of held flags, all off.
-- @param n integer Number of flags
-- @param seconds number|nil Hold time (default FlagHold.DEFAULT_SECONDS)
-- @return table Held flags: on[1..n] (current held state)
function FlagHold.new(n, seconds)
    local hold = { n = n, seconds = seconds or FlagHold.DEFAULT_SECONDS, left = {}, on = {} }
    for i = 1, n do
        hold.left[i], hold.on[i] = 0, false
    end
    return hold
end

--- Feeds flag i for this frame.
-- @param hold table From FlagHold.new
-- @param i integer Flag index
-- @param raw boolean Flag as read this frame
-- @param dt number Frame time in seconds (0 = paused: state kept)
-- @return boolean Held state
function FlagHold.step(hold, i, raw, dt)
    if raw then
        hold.left[i] = hold.seconds
    elseif dt > 0 then
        local left = hold.left[i] - dt
        hold.left[i] = left > 0 and left or 0
    end
    local on = raw or hold.left[i] > 0
    hold.on[i] = on
    return on
end

--- Changes the hold time; held flags run out on the new time.
-- @param hold table From FlagHold.new
-- @param seconds number Hold time (0 = raw flags)
function FlagHold.setSeconds(hold, seconds)
    if seconds < 0 then seconds = 0 end
    if hold.seconds == seconds then return end
    hold.seconds = seconds
    for i = 1, hold.n do
        if hold.left[i] > seconds then hold.left[i] = seconds end
    end
end

--- Turns every flag off.
-- @param hold table From FlagHold.new
function FlagHold.reset(hold)
    for i = 1, hold.n do
        hold.left[i], hold.on[i] = 0, false
    end
end

return FlagHold
