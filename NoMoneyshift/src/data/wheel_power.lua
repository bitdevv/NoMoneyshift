-- app/NoMoneyshift/src/data/wheel_power.lua
-- Data module: live power at the driven wheels, the sum of each driven
-- wheel's drive torque (ac.getCarPhysics) times its angular speed (ac.getCar).

local WheelPower = {}

--- @param carIndex integer 0-based car index
-- @param car ac.StateCar Same car (wheel angular speeds)
-- @param wheels table 0-based driven wheel indices (CarSpecs drivenWheels)
-- @return number|nil Watts at the driven wheels; nil without physics data
--   (replays, remote cars) or with extended physics off (driveTorque reads -1)
-- @return number Mean driven wheel angular speed magnitude (rad/s)
function WheelPower.read(carIndex, car, wheels)
    local physics = ac.getCarPhysics(carIndex)
    if not physics then return nil, 0 end
    local watts, omega = 0, 0
    for i = 1, #wheels do
        local w = wheels[i]
        local torque = physics.wheels[w].driveTorque
        if torque == -1 then return nil, 0 end
        -- Magnitudes: the sign conventions of driveTorque and angularSpeed
        -- may differ, and only driving (full throttle) frames are measured.
        local speed = math.abs(car.wheels[w].angularSpeed)
        watts = watts + math.abs(torque) * speed
        omega = omega + speed
    end
    return watts, omega / #wheels
end

return WheelPower
