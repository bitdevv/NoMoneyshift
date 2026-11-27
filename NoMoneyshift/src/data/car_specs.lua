-- app/NoMoneyshift/src/data/car_specs.lua
-- Data access module: reads car physics files through CSP (data.acd is
-- supported transparently) and returns plain tables for the core layer.
--
-- Read patterns follow SetupEngineerV2's in-game probes: INI values come
-- from the raw `sections` table (falling back to :get), and LUTs are read
-- via serialize(true) because walking getPointInput past the end returns
-- non-finite garbage instead of NaN.

local TorqueCurve = require("src.core.torque_curve")

local parseLut = TorqueCurve.parseLut

local CarSpecs = {}

local MAX_TURBOS = 10
local MAX_GEARS = 14

local function rawValue(ini, section, key)
    local ok, v = pcall(function() return ini.sections[section][key] end)
    if not ok then return nil end
    if type(v) == "table" then return v[1] end
    return v
end

local function iniNumber(ini, section, key)
    local n = tonumber(rawValue(ini, section, key))
    if n then return n end
    local ok, v = pcall(function() return ini:get(section, key, 0) end)
    return ok and tonumber(v) or nil
end

local function iniString(ini, section, key)
    local v = rawValue(ini, section, key)
    if v ~= nil and v ~= "" then return tostring(v) end
    return nil
end

local function loadIni(carIndex, fileName)
    local ok, ini = pcall(ac.INIConfig.carData, carIndex, fileName)
    if ok and ini then return ini end
    return nil
end

local function readCurve(carIndex, engine)
    local lutName = iniString(engine, "HEADER", "POWER_CURVE") or "power.lut"
    local ok, text = pcall(function()
        local lut = ac.DataLUT11.carData(carIndex, lutName)
        return lut and lut:serialize(true)
    end)
    if not ok then return {}, {} end
    return parseLut(text)
end

local function readTurbos(engine)
    local turbos = {}
    for i = 0, MAX_TURBOS - 1 do
        local section = "TURBO_" .. i
        local maxBoost = iniNumber(engine, section, "MAX_BOOST")
        if not maxBoost then break end
        turbos[#turbos + 1] = {
            maxBoost = maxBoost,
            referenceRpm = iniNumber(engine, section, "REFERENCE_RPM") or 0,
            gamma = iniNumber(engine, section, "GAMMA") or 1,
            wastegate = iniNumber(engine, section, "WASTEGATE") or 0,
            displayMaxBoost = iniNumber(engine, section, "DISPLAY_MAX_BOOST") or 0,
        }
    end
    return turbos
end

local function readRatios(drivetrain)
    local count = iniNumber(drivetrain, "GEARS", "COUNT")
    if not count or count < 1 or count > MAX_GEARS then return nil end
    local ratios = {}
    for g = 1, math.floor(count) do
        local r = iniNumber(drivetrain, "GEARS", "GEAR_" .. g)
        if not r or r <= 0 then return nil end
        ratios[g] = r
    end
    return ratios
end

-- Gearbox upshift duration: drivetrain.ini [GEARBOX] CHANGE_UP_TIME is in ms.
-- nil when the car does not state one.
local function readUpshiftSeconds(drivetrain)
    local ms = iniNumber(drivetrain, "GEARBOX", "CHANGE_UP_TIME")
    if not ms or ms <= 0 then return nil end
    return ms / 1000
end

-- Driven wheel indices (0 FL, 1 FR, 2 RL, 3 RR) by drivetrain.ini TRACTION TYPE.
local DRIVEN_WHEELS = {
    FWD = { 0, 1 },
    RWD = { 2, 3 },
    AWD = { 0, 1, 2, 3 },
}

local function drivenWheels(drivetrain)
    local traction = (iniString(drivetrain, "TRACTION", "TYPE") or "RWD"):upper()
    if traction:sub(1, 3) == "AWD" then return DRIVEN_WHEELS.AWD end
    return DRIVEN_WHEELS[traction] or DRIVEN_WHEELS.RWD
end

--- Loads engine torque curve, turbos, limiter, gear ratios, final drive and
-- driven wheels for a car.
-- @param carIndex integer 0-based car index
-- @return table|nil { rpm, nm, turbos, limiter, ratios, final, drivenWheels, upshiftSeconds|nil }, string|nil error
function CarSpecs.load(carIndex)
    local engine = loadIni(carIndex, "engine.ini")
    if not engine then return nil, "Cannot read engine.ini" end
    local drivetrain = loadIni(carIndex, "drivetrain.ini")
    if not drivetrain then return nil, "Cannot read drivetrain.ini" end

    local rpm, nm = readCurve(carIndex, engine)
    if #rpm < 2 then return nil, "Cannot read power curve" end
    local ratios = readRatios(drivetrain)
    if not ratios then return nil, "Cannot read gear ratios" end

    local limiter = iniNumber(engine, "ENGINE_DATA", "LIMITER") or 0
    if limiter <= 0 then
        local car = ac.getCar(carIndex)
        limiter = car and car.rpmLimiter or 0
    end
    return { rpm = rpm, nm = nm, turbos = readTurbos(engine), limiter = limiter, ratios = ratios,
        final = iniNumber(drivetrain, "GEARS", "FINAL") or 0, drivenWheels = drivenWheels(drivetrain),
        upshiftSeconds = readUpshiftSeconds(drivetrain) }
end

--- Copies the live (setup-adjusted) final drive ratio into spec.final.
-- @param carIndex integer 0-based car index
-- @param spec table From CarSpecs.load
function CarSpecs.refreshFinal(carIndex, spec)
    local ok, final = pcall(function()
        local physics = ac.getCarPhysics(carIndex)
        return physics and physics.isAvailable and physics.finalRatio
    end)
    if ok and type(final) == "number" and final > 0 then spec.final = final end
end

--- Average radius of the driven tyres, from live car state.
-- @param car table ac.getCar() state
-- @param wheels table Driven wheel indices from CarSpecs.load
-- @return number Radius in metres, 0 if unavailable
function CarSpecs.drivenTyreRadius(car, wheels)
    local ok, radius = pcall(function()
        local sum = 0
        for i = 1, #wheels do sum = sum + car.wheels[wheels[i]].tyreRadius end
        return sum / #wheels
    end)
    return ok and radius or 0
end

--- Copies live (setup-adjusted) forward gear ratios into `ratios` in place.
-- Expects CSP gearRatios as [0] = reverse, [1] = neutral (0), [2..] = forward
-- gears; any other layout is rejected and the drivetrain.ini ratios are kept.
-- @param carIndex integer 0-based car index
-- @param ratios table Forward ratios to update
-- @return boolean True when at least one ratio changed
function CarSpecs.refreshRatios(carIndex, ratios)
    local ok, live = pcall(function()
        local physics = ac.getCarPhysics(carIndex)
        return physics and physics.isAvailable and physics.gearRatios
    end)
    if not ok or not live or #live + 1 ~= #ratios + 2 or live[1] ~= 0 then return false end
    local changed = false
    for g = 1, #ratios do
        local r = live[g + 1]
        if r > 0 and math.abs(r - ratios[g]) > 1e-4 then
            ratios[g] = r
            changed = true
        end
    end
    return changed
end

return CarSpecs
