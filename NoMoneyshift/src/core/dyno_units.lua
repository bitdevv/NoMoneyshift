-- app/NoMoneyshift/src/core/dyno_units.lua
-- Pure domain module: display units for the dyno sheet, as factors from SI
-- (power from watts, torque from Nm). No ui.* / ac.* calls here by design.

local DynoUnits = {}

--- Selectable power units, in menu order: { key, label, perWatt }.
DynoUnits.POWER = {
    { key = "hp", label = "hp", perWatt = 1 / 745.7 },
    { key = "kW", label = "kW", perWatt = 1 / 1000 },
    { key = "PS", label = "PS", perWatt = 1 / 735.499 },
}

--- Selectable torque units, in menu order: { key, label, perNm }.
DynoUnits.TORQUE = {
    { key = "Nm", label = "Nm", perNm = 1 },
    { key = "lb-ft", label = "lb-ft", perNm = 0.737562 },
    { key = "kgm", label = "kgm", perNm = 1 / 9.80665 },
}

local function find(list, key)
    for i = 1, #list do
        if list[i].key == key then return list[i] end
    end
    return list[1]
end

--- @param key string|nil Power unit key; unknown keys fall back to hp
-- @return table { key, label, perWatt }
function DynoUnits.power(key)
    return find(DynoUnits.POWER, key)
end

--- @param key string|nil Torque unit key; unknown keys fall back to Nm
-- @return table { key, label, perNm }
function DynoUnits.torque(key)
    return find(DynoUnits.TORQUE, key)
end

return DynoUnits
