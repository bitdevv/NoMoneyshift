-- app/NoMoneyshift/src/core/wheel_lock.lua
-- Wheel lockup rule: under braking a tyre is locked once its surface speed
-- (angular speed x radius) falls well below the speed of the ground under
-- it along the wheel's heading. ABS keeps slip around 10-20 %, so the
-- threshold sits above that; spinning wheels (surface faster than ground)
-- never count.

local WheelLock = {}

-- Locked when the tyre surface turns slower than this share of ground speed.
WheelLock.LOCK_RATIO = 0.7
-- Below this ground speed (m/s) slip ratios are noise.
WheelLock.MIN_SPEED = 3

local LOCK_RATIO = WheelLock.LOCK_RATIO
local MIN_SPEED = WheelLock.MIN_SPEED
local abs = math.abs

--- @param surfaceSpeed number Tyre surface speed in m/s (sign ignored)
-- @param groundSpeed number Ground speed along the wheel heading in m/s (sign ignored)
-- @return boolean True when the wheel is locked (or close to it)
function WheelLock.isLocked(surfaceSpeed, groundSpeed)
    if surfaceSpeed == nil or groundSpeed == nil then return false end
    local ground = abs(groundSpeed)
    if ground < MIN_SPEED then return false end
    return abs(surfaceSpeed) < ground * LOCK_RATIO
end

return WheelLock
