-- app/NoMoneyshift/src/core/pedal_trace.lua
-- Rolling history of pedal positions plus ABS and per-wheel lockup flags,
-- sampled at a fixed rate so the graph scrolls at the same speed at any
-- frame rate. Flags are OR-ed over the frames between two samples so a
-- one-frame ABS pulse or lockup is never dropped.
--
-- Storage is a ring buffer of plain arrays (no per-sample tables): sample k
-- (1 = oldest, count = newest) lives at PedalTrace.slot(trace, k).

local PedalTrace = {}

PedalTrace.SAMPLE_HZ = 60
PedalTrace.WHEELS = 4
local INTERVAL = 1 / PedalTrace.SAMPLE_HZ
-- Float slack so frame times that add up to exactly one interval sample.
local DUE = INTERVAL - 1e-9
local WHEELS = PedalTrace.WHEELS
local DEFAULT_SECONDS = 5
local MIN_SECONDS = 1
local floor = math.floor

local function clear(trace)
    trace.count, trace.head, trace.acc, trace.total = 0, 0, 0, 0
    trace.pendingAbs = false
    for w = 1, WHEELS do trace.pendingLock[w] = false end
    trace.version = trace.version + 1
end

--- Creates an empty trace.
-- @param seconds number|nil Visible history in seconds (default 5)
-- @return table Trace: cap, count, gas[], brake[], clutch[], handbrake[], abs[], lock[w][]
function PedalTrace.new(seconds)
    local trace = {
        cap = 0, count = 0, head = 0, acc = 0, seconds = 0,
        -- Samples pushed since the last clear (stable sample numbers).
        total = 0,
        gas = {}, brake = {}, clutch = {}, handbrake = {}, abs = {}, lock = {},
        pendingAbs = false, pendingLock = {},
        -- Bumped on reset or resize.
        version = 0,
    }
    for w = 1, WHEELS do trace.lock[w] = {} end
    PedalTrace.setSeconds(trace, seconds or DEFAULT_SECONDS)
    return trace
end

--- Changes the history length; clears the trace when it actually changes.
-- @param trace table From PedalTrace.new
-- @param seconds number Visible history in seconds
function PedalTrace.setSeconds(trace, seconds)
    if seconds < MIN_SECONDS then seconds = MIN_SECONDS end
    if trace.seconds == seconds then return end
    trace.seconds = seconds
    trace.cap = floor(seconds * PedalTrace.SAMPLE_HZ + 0.5)
    clear(trace)
end

--- Clears the history (keeps the length).
PedalTrace.reset = clear

--- Ring buffer slot of sample k (1 = oldest).
-- @param trace table
-- @param k integer 1..trace.count
-- @return integer
function PedalTrace.slot(trace, k)
    return (trace.head - trace.count + k - 1) % trace.cap + 1
end

local function push(trace, gas, brake, clutch, handbrake)
    local i = trace.head % trace.cap + 1
    trace.head, trace.total = i, trace.total + 1
    if trace.count < trace.cap then trace.count = trace.count + 1 end
    trace.gas[i], trace.brake[i], trace.clutch[i], trace.handbrake[i] = gas, brake, clutch, handbrake
    trace.abs[i] = trace.pendingAbs
    trace.pendingAbs = false
    for w = 1, WHEELS do
        trace.lock[w][i] = trace.pendingLock[w]
        trace.pendingLock[w] = false
    end
end

--- Feeds one frame of inputs.
-- @param trace table From PedalTrace.new
-- @param dt number Frame time in seconds (0 = paused, ignored)
-- @param gas number Throttle 0..1
-- @param brake number Brake 0..1
-- @param clutch number Clutch pedal 0..1 (1 = pressed)
-- @param handbrake number Handbrake 0..1
-- @param abs boolean ABS acting this frame
-- @param locks table Booleans per wheel 1..4 (FL, FR, RL, RR), read only
function PedalTrace.step(trace, dt, gas, brake, clutch, handbrake, abs, locks)
    if not (dt > 0) then return end
    if abs then trace.pendingAbs = true end
    for w = 1, WHEELS do
        if locks[w] then trace.pendingLock[w] = true end
    end
    trace.acc = trace.acc + dt
    -- A long hitch adds at most one screen of samples.
    local n = 0
    while trace.acc >= DUE and n < trace.cap do
        trace.acc = trace.acc - INTERVAL
        push(trace, gas, brake, clutch, handbrake)
        n = n + 1
    end
    if trace.acc >= DUE then trace.acc = 0 end
end

return PedalTrace
