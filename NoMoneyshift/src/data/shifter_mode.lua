-- app/NoMoneyshift/src/data/shifter_mode.lua
-- Data access module: switches the user's input between H-pattern and
-- sequential by toggling [SHIFTER] ACTIVE in cfg/controls.ini and reloading
-- control settings (same technique as the comfy shifter app). Auto shift
-- needs sequential: gear up / down requests are ignored while an H-shifter
-- is the active input.

local ShifterMode = {}

local MESSAGE_TITLE = "NoMoneyshift"

local function loadControls()
    local ok, ini = pcall(function()
        return ac.INIConfig.load(ac.getFolder(ac.FolderID.Cfg) .. "\\controls.ini")
    end)
    if ok then return ini end
    return nil
end

local function hPatternActive(ini)
    local ok, v = pcall(function() return ini:get("SHIFTER", "ACTIVE", 0) end)
    return ok and tonumber(v) == 1
end

local function setHPattern(ini, active, message)
    local ok = pcall(function()
        ini:setAndSave("SHIFTER", "ACTIVE", active and 1 or 0)
        ac.reloadControlSettings()
    end)
    if ok then pcall(ac.setSystemMessage, MESSAGE_TITLE, message) end
    return ok
end

--- Turns the H-shifter off if it is the active input.
-- @return boolean True when it was switched off (caller should restore it later)
function ShifterMode.useSequential()
    local ini = loadControls()
    if not ini or not hPatternActive(ini) then return false end
    return setHPattern(ini, false, "Auto shift on: H-shifter off, using sequential")
end

--- Turns the H-shifter back on.
-- @return boolean True when controls.ini was updated
function ShifterMode.restoreHPattern()
    local ini = loadControls()
    if not ini then return false end
    return setHPattern(ini, true, "Auto shift off: H-shifter restored")
end

return ShifterMode
