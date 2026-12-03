-- app/NoMoneyshift/src/data/shenanigans.lua
-- Per-frame glue for the Shenanigans window: flashes the high beams while the
-- bound button is held, and honks the horn after a crash. Decisions come from
-- src/core (FlashPulse, CrashHorn); this module only reads the car and calls CSP.

local FlashPulse = require("src.core.flash_pulse")
local CrashHorn = require("src.core.crash_horn")
local FlashButton = require("src.data.flash_button")
local Gearbox = require("src.data.gearbox")

local pulseStep = FlashPulse.step
local crashStep = CrashHorn.step
local buttonHeld = FlashButton.held
local flashLights = FlashButton.flash
local setHorn = Gearbox.setHorn

local Shenanigans = {}

local pulse = FlashPulse.new()
local crash = CrashHorn.new()
local hornOn = false

local function updateFlash(dt, settings)
    local held = settings.shenFlashEnabled and buttonHeld()
    if pulseStep(pulse, held, dt, settings.shenFlashHz) then flashLights() end
end

local function updateHorn(car, dt, settings)
    local honk = false
    if settings.shenCrashBeep then
        honk = crashStep(crash, car.collidedWith, dt,
            settings.shenCrashCars, settings.shenCrashTrack)
    else
        CrashHorn.reset(crash)
    end
    if honk == hornOn then return end
    hornOn = honk
    setHorn(0, honk)
end

-- Window closed: horn released, state cleared.
local function release()
    CrashHorn.reset(crash)
    pulse.wait = 0
    if hornOn then
        hornOn = false
        setHorn(0, false)
    end
end

--- Runs one frame of every enabled shenanigan, or stops them all.
-- @param open boolean The Shenanigans window is open
-- @param car ac.StateCar
-- @param dt number Frame time in seconds (0 while paused)
-- @param settings table Plain settings copy (shen* fields)
function Shenanigans.update(open, car, dt, settings)
    if not open then return release() end
    updateFlash(dt, settings)
    updateHorn(car, dt, settings)
end

return Shenanigans
