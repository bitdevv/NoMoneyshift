-- app/NoMoneyshift/src/ui/g_window.lua
-- Window controller for the g-force spider graph: owns the GEnvelope, feeds
-- it the car's local acceleration (in g, as CSP reports it) each frame, draws
-- it and connects its settings panel to the persisted settings.
--
-- Screen orientation: CSP's local acceleration has x = lateral and
-- z = longitudinal. Flip a sign below if the graph turns out mirrored.

local GEnvelope = require("src.core.g_envelope")
local GGraph = require("src.ui.g_graph")
local GSettingsPanel = require("src.ui.g_settings_panel")

local envelopeStep = GEnvelope.step
local drawGraph = GGraph.draw

-- +1 draws positive car x to the right / positive car z up.
local LAT_SIGN = 1
local LONG_SIGN = -1
local SPOKES = 12

local GWindow = {}

local envelope = GEnvelope.new(SPOKES)

--- Feeds the envelope with this frame's g-forces.
-- @param car ac.StateCar
-- @param dt number Frame time in seconds (pass 0 while paused)
function GWindow.update(car, dt)
    local accel = car.acceleration
    if not accel then return end
    envelopeStep(envelope, accel.x * LAT_SIGN, accel.z * LONG_SIGN, dt)
end

--- Draws the g-force window.
function GWindow.draw()
    if drawGraph(envelope, envelope.lat, envelope.long) then
        GEnvelope.reset(envelope)
    end
end

--- Brings the graph scale in line with the settings (also at load and after
-- "Reset to defaults"); records are kept.
-- @param settings table Plain settings copy, already refreshed
function GWindow.applySettings(settings)
    GEnvelope.setFloor(envelope, settings.gForceFloorG)
end

--- Draws the g-force settings controls into the persisted settings; the
-- caller refreshes its plain copy and calls GWindow.applySettings afterwards.
-- @param stored table Persisted settings
GWindow.drawSettings = GSettingsPanel.draw

return GWindow
