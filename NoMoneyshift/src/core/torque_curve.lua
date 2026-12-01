-- app/NoMoneyshift/src/core/torque_curve.lua
-- Pure domain module: engine torque vs rpm from power.lut points plus
-- steady-state full-throttle turbo boost. No ui.* / ac.* calls here by design.

local TorqueCurve = {}

local function boostAt(turbos, rpm)
    local total = 0.0
    for i = 1, #turbos do
        local t = turbos[i]
        local b = t.maxBoost * math.min(1.0, (rpm / t.referenceRpm) ^ t.gamma)
        if t.wastegate > 0 and b > t.wastegate then b = t.wastegate end
        total = total + b
    end
    return total
end

local function sanitizeTurbo(t)
    if (t.maxBoost or 0) <= 0 or (t.referenceRpm or 0) <= 0 then return nil end
    return { maxBoost = t.maxBoost, referenceRpm = t.referenceRpm,
        gamma = t.gamma or 1.0, wastegate = t.wastegate or 0.0 }
end

local function sanitizeTurbos(turbos)
    local out = {}
    if type(turbos) ~= "table" then return out end
    for i = 1, #turbos do
        out[#out + 1] = sanitizeTurbo(turbos[i])
    end
    return out
end

--- Parses long-format LUT text ("rpm|torque" lines) into parallel arrays.
-- Blank and unparsable rows are skipped, never defaulted.
-- @param text string Output of DataLUT11:serialize(true)
-- @return table rpm, table nm
function TorqueCurve.parseLut(text)
    local rpm, nm = {}, {}
    if type(text) ~= "string" then return rpm, nm end
    for line in text:gmatch("[^\r\n]+") do
        local xs, ys = line:match("^%s*([^|=]+)%s*[|=]%s*([^|=]+)%s*$")
        local x, y = tonumber(xs), tonumber(ys)
        if x and y and x == x and y == y then
            rpm[#rpm + 1] = x
            nm[#nm + 1] = y
        end
    end
    return rpm, nm
end

--- Builds a curve from parallel rpm / torque arrays (rpm ascending).
-- @param rpm table Array of rpm points
-- @param nm table Array of base torque values (Nm, as in power.lut)
-- @param turbos table|nil Array of { maxBoost, referenceRpm, gamma, wastegate }
-- @return table|nil curve, string|nil error
function TorqueCurve.new(rpm, nm, turbos)
    if type(rpm) ~= "table" or type(nm) ~= "table" or #rpm < 2 or #rpm ~= #nm then
        return nil, "Torque curve needs at least 2 matching rpm/torque points"
    end
    for i = 2, #rpm do
        if rpm[i] <= rpm[i - 1] then
            return nil, "Torque curve rpm points must be ascending"
        end
    end
    return { rpm = rpm, nm = nm, n = #rpm, turbos = sanitizeTurbos(turbos) }
end

--- Base (unboosted) torque, linear interpolation, clamped at the ends.
-- @param curve table From TorqueCurve.new
-- @param rpm number
-- @return number Torque in Nm
function TorqueCurve.baseAt(curve, rpm)
    local xs, ys, n = curve.rpm, curve.nm, curve.n
    if rpm <= xs[1] then return ys[1] end
    if rpm >= xs[n] then return ys[n] end
    local lo, hi = 1, n
    while hi - lo > 1 do
        local mid = math.floor((lo + hi) / 2)
        if xs[mid] <= rpm then lo = mid else hi = mid end
    end
    local f = (rpm - xs[lo]) / (xs[hi] - xs[lo])
    return ys[lo] + (ys[hi] - ys[lo]) * f
end

--- Full-throttle torque including turbo boost.
-- @param curve table From TorqueCurve.new
-- @param rpm number
-- @return number Torque in Nm
function TorqueCurve.at(curve, rpm)
    local base = TorqueCurve.baseAt(curve, rpm)
    if #curve.turbos == 0 then return base end
    return base * (1.0 + boostAt(curve.turbos, rpm))
end

--- Peak steady-state boost across all turbos (each capped by its wastegate).
-- @param curve table From TorqueCurve.new
-- @return number Boost in bar, 0 for naturally aspirated engines
function TorqueCurve.peakBoost(curve)
    local total = 0.0
    for i = 1, #curve.turbos do
        local t = curve.turbos[i]
        local b = t.maxBoost
        if t.wastegate > 0 and b > t.wastegate then b = t.wastegate end
        total = total + b
    end
    return total
end

--- Boost gauge scale: the car's own DISPLAY_MAX_BOOST when set, else the
-- modelled peak.
-- @param curve table From TorqueCurve.new
-- @param turbos table Raw turbo specs with displayMaxBoost (CarSpecs)
-- @return number Boost in bar
function TorqueCurve.gaugeMaxBoost(curve, turbos)
    local display = 0.0
    for i = 1, #turbos do
        display = display + (turbos[i].displayMaxBoost or 0)
    end
    if display > 0 then return display end
    return TorqueCurve.peakBoost(curve)
end

--- @return number Lowest rpm covered by the curve
function TorqueCurve.minRpm(curve)
    return curve.rpm[1]
end

return TorqueCurve
