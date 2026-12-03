-- app/NoMoneyshift/src/core/crash_horn.lua
-- Decides when the horn sounds after a crash. A crash is a new contact: the
-- car's collision target going from "none" to a car or the track. The horn
-- then stays on for a fixed time.

local CrashHorn = {}

-- Seconds the horn sounds after a crash.
CrashHorn.HORN_SECONDS = 0.6

local NO_CONTACT = -1
local TRACK = 0

--- Creates the crash state.
-- @return table Crash state
function CrashHorn.new()
    return { touching = false, left = 0 }
end

--- Clears the state (horn off, contact forgotten).
-- @param crash table From CrashHorn.new
function CrashHorn.reset(crash)
    crash.touching, crash.left = false, 0
end

local function wanted(target, withCars, withTrack)
    if target == TRACK then return withTrack end
    return withCars
end

--- Advances one frame.
-- @param crash table From CrashHorn.new
-- @param collidedWith number ac.StateCar.collidedWith: -1 none, 0 track, > 0 a car
-- @param dt number Frame time in seconds (0 = paused: state kept)
-- @param withCars boolean Honk for contact with another car
-- @param withTrack boolean Honk for contact with the track (walls, terrain)
-- @return boolean True while the horn should sound
function CrashHorn.step(crash, collidedWith, dt, withCars, withTrack)
    local touching = collidedWith ~= nil and collidedWith ~= NO_CONTACT
    if touching and not crash.touching and wanted(collidedWith, withCars, withTrack) then
        crash.left = CrashHorn.HORN_SECONDS
    end
    crash.touching = touching
    if crash.left <= 0 then return false end
    crash.left = crash.left - dt
    return true
end

return CrashHorn
