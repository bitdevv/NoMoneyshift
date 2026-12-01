-- app/NoMoneyshift/src/core/steer_trace.lua
-- Rolling history of steering wheel position and force feedback, sampled at
-- a fixed rate so the graph scrolls at the same speed at any frame rate.
-- The FFB clipping flag is OR-ed over the frames between two samples so a
-- one-frame clip is never dropped.
--
-- Same ring buffer layout as PedalTrace (cap, count, head, total), so
-- ColumnMerge works on its series: sample k (1 = oldest, count = newest)
-- lives at SteerTrace.slot(trace, k).

local SteerTrace = {}

SteerTrace.SAMPLE_HZ = 60
local INTERVAL = 1 / SteerTrace.SAMPLE_HZ
-- Float slack so frame times that add up to exactly one interval sample.
local DUE = INTERVAL - 1e-9
local DEFAULT_SECONDS = 5
local MIN_SECONDS = 1
-- |FFB| at or over this is clipping (AC's output is saturated at 1).
SteerTrace.CLIP_LEVEL = 0.999
local CLIP_LEVEL = SteerTrace.CLIP_LEVEL
local floor = math.floor

local function clamp1(v)
    if v > 1 then return 1 end
    if v < -1 then return -1 end
    return v
end

--- Steering wheel angle as a share of the car's lock, clamped to -1..1.
-- @param steerDeg number Steering wheel angle in degrees
-- @param lockDeg number Steering wheel angle at full lock in degrees
-- @return number -1..1 (0 when the lock is unknown)
function SteerTrace.normalize(steerDeg, lockDeg)
    if not (lockDeg > 0) then return 0 end
    return clamp1(steerDeg / lockDeg)
end

--- @param ffb number Signed FFB output (1 = full scale)
-- @return boolean True when the output is saturated
function SteerTrace.isClipping(ffb)
    return ffb >= CLIP_LEVEL or ffb <= -CLIP_LEVEL
end
local isClipping = SteerTrace.isClipping

local function clear(trace)
    trace.count, trace.head, trace.acc, trace.total = 0, 0, 0, 0
    trace.pendingClip = false
    trace.version = trace.version + 1
end

--- Creates an empty trace.
-- @param seconds number|nil Visible history in seconds (default 5)
-- @return table Trace: cap, count, steer[] (-1..1), ffb[] (-1..1), clip[]
function SteerTrace.new(seconds)
    local trace = {
        cap = 0, count = 0, head = 0, acc = 0, seconds = 0, total = 0,
        steer = {}, ffb = {}, clip = {}, pendingClip = false, version = 0,
    }
    SteerTrace.setSeconds(trace, seconds or DEFAULT_SECONDS)
    return trace
end

--- Changes the history length; clears the trace when it actually changes.
-- @param trace table From SteerTrace.new
-- @param seconds number Visible history in seconds
function SteerTrace.setSeconds(trace, seconds)
    if seconds < MIN_SECONDS then seconds = MIN_SECONDS end
    if trace.seconds == seconds then return end
    trace.seconds = seconds
    trace.cap = floor(seconds * SteerTrace.SAMPLE_HZ + 0.5)
    clear(trace)
end

--- Clears the history (keeps the length).
SteerTrace.reset = clear

--- Ring buffer slot of sample k (1 = oldest).
-- @param trace table
-- @param k integer 1..trace.count
-- @return integer
function SteerTrace.slot(trace, k)
    return (trace.head - trace.count + k - 1) % trace.cap + 1
end

local function push(trace, steer, ffb)
    local i = trace.head % trace.cap + 1
    trace.head, trace.total = i, trace.total + 1
    if trace.count < trace.cap then trace.count = trace.count + 1 end
    trace.steer[i], trace.ffb[i] = steer, clamp1(ffb)
    trace.clip[i] = trace.pendingClip
    trace.pendingClip = false
end

--- Feeds one frame of inputs.
-- @param trace table From SteerTrace.new
-- @param dt number Frame time in seconds (0 = paused, ignored)
-- @param steer number Steering position -1..1 (SteerTrace.normalize)
-- @param ffb number Signed FFB output (1 = full scale; stored clamped)
function SteerTrace.step(trace, dt, steer, ffb)
    if not (dt > 0) then return end
    if isClipping(ffb) then trace.pendingClip = true end
    trace.acc = trace.acc + dt
    -- A long hitch adds at most one screen of samples.
    local n = 0
    while trace.acc >= DUE and n < trace.cap do
        trace.acc = trace.acc - INTERVAL
        push(trace, steer, ffb)
        n = n + 1
    end
    if trace.acc >= DUE then trace.acc = 0 end
end

return SteerTrace
