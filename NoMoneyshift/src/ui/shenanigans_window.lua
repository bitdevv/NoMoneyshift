-- app/NoMoneyshift/src/ui/shenanigans_window.lua
-- Window for the Shenanigans: toggles (and the flash rate and button binding)
-- written straight into the persisted settings.

local SettingsControls = require("src.ui.settings_controls")
local FlashButton = require("src.data.flash_button")

local slider = SettingsControls.slider
local toggle = SettingsControls.toggle

local ShenanigansWindow = {}

local MIN_HZ = 1
local MAX_HZ = 15

local buttonSize = vec2(0, 0)

local function drawFlash(settings)
    toggle(settings, "Flash high beams while the button is held", "shenFlashEnabled")
    if not settings.shenFlashEnabled then return end
    local button = FlashButton.get()
    if button then
        ui.text("Button")
        button:control(buttonSize)
    else
        ui.textWrapped("Button binding is not available in this CSP version.")
    end
    slider(settings, "Flash rate", "##shenFlashHz", "shenFlashHz", MIN_HZ, MAX_HZ, "%.0f Hz", 1)
end

local function drawCrash(settings)
    toggle(settings, "Beep on crash", "shenCrashBeep")
    if not settings.shenCrashBeep then return end
    ui.indent()
    toggle(settings, "With another car", "shenCrashCars")
    toggle(settings, "With terrain (walls, barriers)", "shenCrashTrack")
    ui.unindent()
end

--- Draws the Shenanigans window.
-- @param settings table Persisted settings
function ShenanigansWindow.draw(settings)
    drawFlash(settings)
    ui.separator()
    drawCrash(settings)
end

return ShenanigansWindow
