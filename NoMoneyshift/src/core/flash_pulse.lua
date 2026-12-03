-- app/NoMoneyshift/src/core/flash_pulse.lua
-- Turns a held button into a steady train of flash pulses at a chosen rate:
-- one pulse the moment the button goes down, then one every 1 / hz seconds.

local FlashPulse = {}

--- Creates the pulse state.
-- @return table Pulse state (time until the next pulse)
function FlashPulse.new()
    return { wait = 0 }
end

--- Advances one frame.
-- @param pulse table From FlashPulse.new
-- @param held boolean Button is held down
-- @param dt number Frame time in seconds (0 = paused: state kept)
-- @param hz number Pulses per second (> 0)
-- @return boolean True when a flash should fire this frame
function FlashPulse.step(pulse, held, dt, hz)
    if not held then
        pulse.wait = 0
        return false
    end
    pulse.wait = pulse.wait - dt
    if pulse.wait > 0 then return false end
    -- Keep the rhythm; after a frame so long it skipped a whole period, start
    -- a fresh one instead of banking a burst of pulses.
    pulse.wait = pulse.wait + 1 / hz
    if pulse.wait <= 0 then pulse.wait = 1 / hz end
    return true
end

return FlashPulse
