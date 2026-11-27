-- app/NoMoneyshift/src/core/lap_average.lua
-- Pure domain module: time-weighted average speed and elapsed time over the
-- current lap, reset when a new lap starts or on request (LapAverage.restart).
-- No ui.* / ac.* calls here by design.

local LapAverage = {}

-- Below this much accumulated time the average is too noisy to show.
local MIN_SECONDS = 0.5

--- @return table Fresh accumulator state
function LapAverage.new()
    return { lapCount = nil, lapTimeMs = 0, startMs = 0, distance = 0.0, seconds = 0.0 }
end

-- A new lap's timer starts from zero, so the elapsed-time origin does too.
local function reset(s, lapCount, lapTimeMs)
    s.lapCount = lapCount
    s.lapTimeMs = lapTimeMs
    s.startMs = 0
    s.distance = 0.0
    s.seconds = 0.0
end

--- Restarts the average and elapsed time from now, mid-lap. The game's own
-- lap timer is untouched; elapsed time is measured from its current value.
-- @param s table From LapAverage.new
function LapAverage.restart(s)
    s.startMs = s.lapTimeMs
    s.distance = 0.0
    s.seconds = 0.0
end

--- Feeds one frame. A new lap starts when the completed-lap count changes
-- or the lap timer jumps backwards (session restart, teleport to pits).
-- @param s table From LapAverage.new
-- @param lapCount integer Completed laps in this session
-- @param lapTimeMs integer Time of the current lap
-- @param speedKmh number Current speed
-- @param dt number Frame time in seconds (0 while paused)
function LapAverage.update(s, lapCount, lapTimeMs, speedKmh, dt)
    if s.lapCount ~= lapCount or lapTimeMs < s.lapTimeMs then
        reset(s, lapCount, lapTimeMs)
    end
    s.lapTimeMs = lapTimeMs
    if dt <= 0 then return end
    s.distance = s.distance + math.max(0, speedKmh) * dt
    s.seconds = s.seconds + dt
end

--- @param s table From LapAverage.new
-- @return number|nil Average speed in km/h, nil until enough time has passed
function LapAverage.value(s)
    if s.seconds < MIN_SECONDS then return nil end
    return s.distance / s.seconds
end

--- @param s table From LapAverage.new
-- @return integer Lap time in ms since the lap started or the last restart
function LapAverage.elapsedMs(s)
    return s.lapTimeMs - s.startMs
end

return LapAverage
