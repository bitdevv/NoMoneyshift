-- app/NoMoneyshift/src/ui/settings_panel.lua
-- Presentation module: contents of the settings window opened from the
-- title bar button, split into tabs. Writes straight into the persisted
-- settings table.

local SettingsControls = require("src.ui.settings_controls")

local SettingsPanel = {}

local RESET_TOOLTIP = "Resets every setting on all tabs (Display, Shift cues and Auto shifter)\n"
    .. "to its default. Turning auto shifter off this way also restores your H-shifter."

-- Per-frame context for the tab callbacks (defined once, not per frame).
local current = {}
local currentStatus = nil
local pointsChanged = false

local function toggle(label, key)
    SettingsControls.toggle(current, label, key)
end

-- Labelled full-width slider bound to a settings key. Returns true when it moved.
local function slider(label, id, key, min, max, format, step)
    return SettingsControls.slider(current, label, id, key, min, max, format, step)
end

local function autoShiftTab()
    toggle("Shift automatically at the optimal points", "autoShift")
    if current.autoShift and currentStatus then ui.text(currentStatus) end
    ui.textWrapped("Upshifts at the optimal point under throttle, downshifts at the optimal point. "
        .. "Works while the app window is open. If an H-shifter is your active input, it is switched "
        .. "to sequential while auto shift runs and restored when you turn it off or close the app.")
    ui.separator()
    ui.textWrapped("Keeps upshifts off the rev limiter (auto shift only; manual cues are unchanged):")
    if slider("Upshift at most at (% of limiter)", "##ceiling", "upshiftCeilingPercent", 90, 100, "%.1f%%", 0.5) then
        pointsChanged = true
    end
    slider("Shift lead while revs rise (ms early)", "##lead", "shiftLeadMs", 0, 300, "%.0f ms", 10)
    ui.separator()
    toggle("Lift throttle during upshifts", "shiftThrottleLift")
    ui.textWrapped("Eases off the throttle for the car's own upshift time. "
        .. "Cars that do not state one are left alone.")
    if current.shiftThrottleLift then
        slider("Throttle kept during the shift", "##keep", "shiftThrottleKeepPercent", 0, 100, "%.0f%%", 5)
    end
end

local function shiftCuesTab()
    if slider("Safe downshift ceiling (% of limiter)", "##safeRev", "safeRevPercent", 85, 100, "%.0f%%", 1) then
        pointsChanged = true
    end
    toggle("Flash optimal shift cues", "flashCues")
    toggle("Show cue text below gauge", "showCueText")
end

local function displayTab()
    toggle("Speed in mph", "useMph")
    toggle("Show speed unit (kmh / mph)", "showUnit")
    toggle("Show rpm number", "showRpm")
    toggle("Show turbo ring (turbo cars)", "showTurbo")
    toggle("Show boost number", "showBoostValue")
    toggle("Show lap average speed (top left, resets each lap)", "showAvgSpeed")
    toggle("Show current lap time (top right)", "showLapTime")
end

local function tabs()
    ui.tabItem("Display", displayTab)
    ui.tabItem("Shift cues", shiftCuesTab)
    ui.tabItem("Auto shifter", autoShiftTab)
end

--- Draws the settings controls.
-- @param settings table From Settings.load
-- @param reset function Called when the user asks for defaults
-- @param autoShiftStatus string|nil Why auto shift is idle, if it is
-- @return boolean True when a setting that affects shift points changed
function SettingsPanel.draw(settings, reset, autoShiftStatus)
    current, currentStatus, pointsChanged = settings, autoShiftStatus, false
    ui.tabBar("nomoneyshiftSettings", tabs)

    ui.separator()
    if ui.button("Reset to defaults") then
        reset(settings)
        pointsChanged = true
    end
    if ui.itemHovered() then ui.setTooltip(RESET_TOOLTIP) end
    return pointsChanged
end

return SettingsPanel
