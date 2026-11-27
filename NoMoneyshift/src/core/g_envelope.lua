-- app/NoMoneyshift/src/core/g_envelope.lua
-- Max g-force envelope for a spider (radar) graph: the plane of lateral and
-- longitudinal g is split into equal sectors around evenly spaced spokes
-- (spoke 1 straight up = +longitudinal, then clockwise towards +lateral), and
-- each spoke keeps the largest combined g seen in its sector.
--
-- Raw g is lightly smoothed first so single-frame spikes (kerbs, contact)
-- cannot set a record. The graph scale starts at a floor (1.3 g by default)
-- and grows to the next multiple of SCALE_STEP once a record goes past it.

local GEnvelope = {}

local DEFAULT_SPOKES = 12
local DEFAULT_FLOOR_G = 1.3
GEnvelope.SCALE_STEP = 0.5
-- Time constant of the smoothing filter in seconds.
local SMOOTH_SECONDS = 0.1

local SCALE_STEP = GEnvelope.SCALE_STEP
local TWO_PI = 2 * math.pi
local atan2 = math.atan2 or math.atan
local sqrt, floor, ceil = math.sqrt, math.floor, math.ceil

--- Creates an empty envelope.
-- @param spokes integer|nil Number of spokes (default 12)
-- @param floorG number|nil Smallest graph scale in g (default 1.3)
-- @return table Envelope: n, max[1..n], scale, peak, lat, long, version
function GEnvelope.new(spokes, floorG)
    local n = spokes or DEFAULT_SPOKES
    local env = {
        n = n,
        max = {},
        floor = floorG or DEFAULT_FLOOR_G,
        scale = floorG or DEFAULT_FLOOR_G,
        peak = 0,
        lat = 0,
        long = 0,
        -- Bumped whenever a record or the scale changes (for label caches).
        version = 0,
    }
    for i = 1, n do env.max[i] = 0 end
    return env
end

--- Spoke whose sector contains the direction (lat, long).
-- @param n integer Number of spokes
-- @param lat number Lateral g (positive = clockwise from up)
-- @param long number Longitudinal g (positive = up)
-- @return integer 1..n
function GEnvelope.spokeIndex(n, lat, long)
    local angle = atan2(lat, long)
    if angle < 0 then angle = angle + TWO_PI end
    return floor(angle / (TWO_PI / n) + 0.5) % n + 1
end

-- Floor, or the next SCALE_STEP multiple above the peak once it is past it.
local function fitScale(env)
    if env.peak <= env.floor then
        env.scale = env.floor
        return
    end
    env.scale = ceil(env.peak / SCALE_STEP) * SCALE_STEP
end

local function record(env, index, g)
    if g <= env.max[index] then return end
    env.max[index] = g
    env.version = env.version + 1
    if g > env.peak then env.peak = g end
    if g > env.scale then fitScale(env) end
end

--- Changes the smallest graph scale, keeping the records.
-- @param env table From GEnvelope.new
-- @param floorG number Smallest graph scale in g
function GEnvelope.setFloor(env, floorG)
    if env.floor == floorG then return end
    env.floor = floorG
    fitScale(env)
    env.version = env.version + 1
end

--- Feeds one frame of g-forces.
-- @param env table From GEnvelope.new
-- @param lat number|nil Raw lateral g
-- @param long number|nil Raw longitudinal g
-- @param dt number Frame time in seconds (0 = paused, ignored)
function GEnvelope.step(env, lat, long, dt)
    if lat == nil or long == nil or not (dt > 0) then return end
    local alpha = dt / (SMOOTH_SECONDS + dt)
    env.lat = env.lat + (lat - env.lat) * alpha
    env.long = env.long + (long - env.long) * alpha
    local g = sqrt(env.lat * env.lat + env.long * env.long)
    if g <= 0 then return end
    record(env, GEnvelope.spokeIndex(env.n, env.lat, env.long), g)
end

--- Clears every record and returns the scale to its floor.
-- @param env table From GEnvelope.new
function GEnvelope.reset(env)
    for i = 1, env.n do env.max[i] = 0 end
    env.peak = 0
    fitScale(env)
    env.version = env.version + 1
end

return GEnvelope
