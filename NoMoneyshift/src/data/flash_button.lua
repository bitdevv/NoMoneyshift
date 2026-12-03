-- app/NoMoneyshift/src/data/flash_button.lua
-- Data access module: the user-bindable "flash high beams" button (stored in
-- AC's controls.ini through CSP) and the CSP call that flashes the lights.

local FlashButton = {}

local button = nil
local unavailable = false

--- The bindable button; created on first use. Nil when CSP lacks ControlButton.
-- @return ac.ControlButton|nil
function FlashButton.get()
    if button or unavailable then return button end
    local ok, b = pcall(ac.ControlButton, "NoMoneyshift/Flash high beams")
    if not ok or not b then
        unavailable = true
        return nil
    end
    button = b
    return button
end

--- True while the bound button is held down.
-- @return boolean
function FlashButton.held()
    local b = FlashButton.get()
    return b ~= nil and b:down()
end

--- Flashes the high beams once.
function FlashButton.flash()
    pcall(ac.flashLights)
end

return FlashButton
