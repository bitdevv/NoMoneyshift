-- app/NoMoneyshift/src/data/settings.lua
-- Data access module: user preferences persisted through CSP ac.storage
-- (saved under Documents\Assetto Corsa\cfg\extension\state\lua).

local Settings = {}

local KEY_PREFIX = "nomoneyshift."

local DEFAULTS = {
    useMph = false,
    safeRevPercent = 95,
    showCueText = true,
    showTurbo = true,
    flashCues = true,
    showRpm = true,
    showBoostValue = true,
    showUnit = true,
    showAvgSpeed = false,
    showLapTime = false,
    autoShift = false,
    -- Auto shift only: highest upshift rpm (% of limiter) and how far ahead
    -- rising rpm is predicted, so the shift lands before the limiter.
    upshiftCeilingPercent = 98.5,
    shiftLeadMs = 100,
    -- Auto shift only: ease off the throttle for the car's upshift time,
    -- keeping this share of the driver's throttle (0 = full cut).
    shiftThrottleLift = false,
    shiftThrottleKeepPercent = 40,
    -- Dyno window: how long rpm must keep dropping to end a measured pull,
    -- and the display units (DynoUnits keys).
    dynoStopSeconds = 0.5,
    dynoPowerUnit = "hp",
    dynoTorqueUnit = "Nm",
    -- G-force window: smallest graph scale in g (grows past it on a record).
    gForceFloorG = 1.3,
    -- Pedal window: seconds of history shown, handbrake line and bar,
    -- per-wheel lockup lanes.
    pedalTraceSeconds = 5,
    pedalShowHandbrake = true,
    pedalShowLockups = true,
    -- Pedal window: ABS and lockup flags stay on this long after they were
    -- last detected, so pulses read as one event (0 = raw).
    pedalFlagHoldMs = 30,
    -- Steering / FFB window: seconds of history shown, which series to show.
    steerTraceSeconds = 5,
    steerShowSteering = true,
    steerShowFfb = true,
    -- Shenanigans window: flash the high beams while a bound button is held
    -- (at this many Hz), and honk the horn after crashing into a car / the track.
    shenFlashEnabled = true,
    shenFlashHz = 6,
    shenCrashBeep = false,
    shenCrashCars = true,
    shenCrashTrack = true,
    -- Internal: auto shift switched the H-shifter off and must turn it back
    -- on. Persisted so the restore survives a session ending in between.
    restoreHShifter = false,
}

-- Internal state that "Reset to defaults" must not wipe.
local KEEP_ON_RESET = { restoreHShifter = true }

--- Loads persisted settings; fields write back automatically when assigned.
-- Falls back to an in-memory copy of the defaults if storage is unavailable.
-- @return table Settings table with the fields of DEFAULTS
function Settings.load()
    local ok, stored = pcall(ac.storage, DEFAULTS, KEY_PREFIX)
    if ok and stored then return stored end
    local copy = {}
    for k, v in pairs(DEFAULTS) do copy[k] = v end
    return copy
end

--- Copies every setting into a plain table. Reading the storage table goes
-- through a metamethod on each access; per-frame code reads the copy instead
-- and the copy is refreshed only when settings may have changed.
-- @param stored table From Settings.load
-- @param into table|nil Table to fill (reused); a new one when nil
-- @return table The plain copy
function Settings.copy(stored, into)
    into = into or {}
    for k in pairs(DEFAULTS) do into[k] = stored[k] end
    return into
end

--- Restores every user-facing field to its default value.
-- @param settings table From Settings.load
function Settings.reset(settings)
    for k, v in pairs(DEFAULTS) do
        if not KEEP_ON_RESET[k] then settings[k] = v end
    end
end

return Settings
