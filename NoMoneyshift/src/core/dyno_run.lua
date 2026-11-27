-- app/NoMoneyshift/src/core/dyno_run.lua
-- Pure domain module: records a measured dyno pull (live power at the wheels)
-- onto the rpm grid of a DynoCurve. Torque is derived from that power at
-- engine rpm, as a chassis dyno sheet reports it. Samples are taken only at
-- full throttle in gear with the clutch locked: engine rpm must match the
-- driven wheels' speed through the gearing (a slipping clutch, e.g. an auto
-- clutch at launch, decouples them even with the pedal released). Samples
-- also need rpm climbing past the highest rpm recorded so far. Once a
-- recording pull has seen rpm drop for run.stopSeconds it is finished and
-- frozen until DynoRun.reset. No ui.* / ac.* calls here.

local DynoRun = {}

local RAD_PER_SEC_TO_RPM = 60 / (2 * math.pi)
local DEFAULT_STOP_SECONDS = 0.5
local MIN_GAS = 0.95
local MIN_CLUTCH_ENGAGED = 0.99
-- Largest engine vs wheel-coupled rpm mismatch (share of engine rpm).
local MAX_CLUTCH_SLIP = 0.05
-- Time constant (s) of the low-pass filter on the noisy per-frame wheel power.
local SMOOTH_SECONDS = 0.1
-- Conditions must hold this long before samples count: skips the flywheel
-- energy dump at the moment the clutch locks up.
local SETTLE_SECONDS = 0.3
-- A pull ending before covering this many rpm is discarded, not kept.
local MIN_PULL_RPM = 1000

-- run.waiting: why the latest frame was not measured (nil while measuring).
DynoRun.WAITING_GEAR = "Waiting: no gear"
DynoRun.WAITING_THROTTLE = "Waiting: full throttle"
DynoRun.WAITING_CLUTCH = "Waiting: clutch pedal"
DynoRun.WAITING_NO_DATA = "Unavailable: no wheel torque data (CSP extended physics off?)"
DynoRun.WAITING_POWER = "Waiting: no power at the wheels"
DynoRun.WAITING_SLIP = "Waiting: clutch slipping"

--- Engine rpm the driven wheels' speed implies through the gearing.
-- @param omega number Mean driven wheel angular speed (rad/s)
-- @param ratio number|nil Current gear ratio
-- @param final number Final drive ratio
-- @return number 0 when the gear ratio is unknown
function DynoRun.coupledRpm(omega, ratio, final)
    if not ratio then return 0 end
    return omega * ratio * final * RAD_PER_SEC_TO_RPM
end

--- @param dyno table From DynoCurve.build (rpm grid and units of the pull)
-- @param stopSeconds number|nil Rpm drop time that ends a pull (default 0.5)
-- @return table run { power, torque, has, n, count, finished, stopSeconds,
--   peakPower, peakPowerRpm, peakTorque, peakTorqueRpm }
function DynoRun.new(dyno, stopSeconds)
    local run = { dyno = dyno, n = dyno.n, power = {}, torque = {}, has = {},
        stopSeconds = stopSeconds or DEFAULT_STOP_SECONDS }
    for i = 1, dyno.n do
        run.power[i], run.torque[i] = 0, 0
    end
    DynoRun.reset(run)
    return run
end

--- Clears the recorded pull and arms a new one (no allocation).
function DynoRun.reset(run)
    for i = 1, run.n do
        run.has[i] = false
    end
    run.count, run.finished, run.waiting = 0, false, nil
    run.lastRpm, run.maxRpm, run.dropTime = 0, 0, 0
    -- First recorded rpm (0 before any sample) and time conditions have held.
    run.startRpm, run.settle = 0, 0
    -- Smoothed wheel power; nil while the measuring conditions are not met.
    run.watts = nil
    run.peakPower, run.peakPowerRpm, run.peakTorque, run.peakTorqueRpm = 0, 0, 0, 0
end

-- Nearest grid point; nil outside the dyno's rpm range.
local function binOf(rpms, n, rpm)
    if rpm < rpms[1] or rpm > rpms[n] then return nil end
    local lo, hi = 1, n
    while hi - lo > 1 do
        local mid = math.floor((lo + hi) / 2)
        if rpms[mid] <= rpm then lo = mid else hi = mid end
    end
    if rpm - rpms[lo] <= rpms[hi] - rpm then return lo end
    return hi
end

local function record(run, rpm, watts)
    local i = binOf(run.dyno.rpm, run.n, rpm)
    if not i then return end
    local dyno = run.dyno
    local power = watts * dyno.powerUnit.perWatt
    -- Torque at engine rpm, as a chassis dyno sheet reports it.
    local torque = watts / (rpm / RAD_PER_SEC_TO_RPM) * dyno.torqueUnit.perNm
    if run.count == 0 then run.startRpm = rpm end
    if not run.has[i] then run.count = run.count + 1 end
    run.has[i], run.power[i], run.torque[i] = true, power, torque
    if power > run.peakPower then run.peakPower, run.peakPowerRpm = power, rpm end
    if torque > run.peakTorque then run.peakTorque, run.peakTorqueRpm = torque, rpm end
end

-- Why this frame cannot be measured (a DynoRun.WAITING_* reason), nil when it can.
local function blockedBy(input)
    if not input.hasData then return DynoRun.WAITING_NO_DATA end
    if input.gear <= 0 then return DynoRun.WAITING_GEAR end
    if input.gas < MIN_GAS then return DynoRun.WAITING_THROTTLE end
    if input.clutch < MIN_CLUTCH_ENGAGED then return DynoRun.WAITING_CLUTCH end
    if input.watts <= 0 then return DynoRun.WAITING_POWER end
    local rpm = input.rpm
    if math.abs(rpm - input.coupledRpm) > rpm * MAX_CLUTCH_SLIP then return DynoRun.WAITING_SLIP end
    return nil
end

-- Low-pass filtered wheel power, restarted whenever measuring was interrupted.
local function smooth(run, watts, dt)
    if not run.watts then
        run.watts = watts
    else
        run.watts = run.watts + (watts - run.watts) * dt / (SMOOTH_SECONDS + dt)
    end
    return run.watts
end

--- Feeds one frame of live data.
-- @param run table From DynoRun.new
-- @param input table { rpm, watts (power at the wheels, W), gas (0..1),
--   clutch (1 = engaged), gear, coupledRpm (DynoRun.coupledRpm),
--   hasData (false when wheel torque is unavailable) }
-- @param dt number Frame time in seconds
-- Rpm dropped for stopSeconds: keep a real pull, discard a too-short one
-- (e.g. a launch bog) and keep measuring.
local function endPull(run)
    if run.maxRpm - run.startRpm >= MIN_PULL_RPM then
        run.finished = true
    else
        DynoRun.reset(run)
    end
end

function DynoRun.step(run, input, dt)
    if run.finished then return end
    local rpm, last = input.rpm, run.lastRpm
    run.lastRpm = rpm
    run.waiting = blockedBy(input)
    local ok = run.waiting == nil
    run.settle = ok and run.settle + dt or 0
    if not ok then run.watts = nil end
    if rpm < last then
        run.dropTime = run.dropTime + dt
        if run.count > 0 and run.dropTime > run.stopSeconds then endPull(run) end
        return
    end
    run.dropTime = 0
    if not ok then return end
    local watts = smooth(run, input.watts, dt)
    if run.settle < SETTLE_SECONDS or rpm <= run.maxRpm then return end
    run.maxRpm = rpm
    record(run, rpm, watts)
end

return DynoRun
