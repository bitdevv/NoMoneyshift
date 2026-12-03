-- app/NoMoneyshift/src/data/gearbox.lua
-- Data access module: sends gear-up / gear-down requests to the user car via
-- CSP's controls override (gearUp / gearDown flags fire on the next physics
-- step and, unlike physics.engageGear, do not invalidate the lap).

local Gearbox = {}

local controls = nil
local unavailable = false

-- Pedal values that, combined with the driver's input, leave it unchanged.
-- The values copied in during a lift must be cleared here when the pedal is
-- handed back: combined, a leftover brake would hold the brake on for good.
local function neutralizePedals(c)
    c.combineAxis = true
    c.gas = 0
    c.brake = 0
    c.handbrake = 0
    c.clutch = 1
end

-- The override object also carries pedals and steering; make sure it only
-- passes the driver's own inputs through.
local function neutralize(c)
    c.steer = math.huge
    neutralizePedals(c)
    c.requestedGearIndex = 0
    c.gearUp = false
    c.gearDown = false
    c.horn = false
end

local function acquire(carIndex)
    if controls or unavailable then return controls end
    local ok, c = pcall(ac.overrideCarControls, carIndex)
    if not ok or not c then
        unavailable = true
        return nil
    end
    neutralize(c)
    controls = c
    return controls
end

--- Requests a shift for this frame, or clears any previous request.
-- @param carIndex integer 0-based car index
-- @param direction string|nil "up", "down" or nil
-- @return boolean False when CSP refused the controls override
function Gearbox.request(carIndex, direction)
    if direction == nil and controls == nil then return not unavailable end
    local c = acquire(carIndex)
    if not c then return false end
    c.gearUp = direction == "up"
    c.gearDown = direction == "down"
    return true
end

--- Holds the horn down or lets it go (the driver's own horn button still works).
-- @param carIndex integer 0-based car index
-- @param on boolean
-- @return boolean False when CSP refused the controls override
function Gearbox.setHorn(carIndex, on)
    if not on and controls == nil then return not unavailable end
    local c = acquire(carIndex)
    if not c then return false end
    c.horn = on
    return true
end

--- Overrides the throttle pedal, or hands it back to the driver.
-- Pedals normally combine with the driver's input (gas takes the max), which
-- can only add throttle; lifting needs combineAxis off, which replaces every
-- pedal, so the driver's brake, clutch and handbrake are passed through.
-- @param carIndex integer 0-based car index
-- @param gas number|nil Throttle (0..1) to force, nil to give the pedal back
-- @param car table ac.getCar() state, supplies the pedals passed through
-- @return boolean False when CSP refused the controls override
function Gearbox.overrideGas(carIndex, gas, car)
    if gas == nil and controls == nil then return not unavailable end
    local c = acquire(carIndex)
    if not c then return false end
    if gas == nil then
        neutralizePedals(c)
        return true
    end
    c.combineAxis = false
    c.gas, c.brake, c.clutch, c.handbrake = gas, car.brake, car.clutch, car.handbrake
    return true
end

return Gearbox
