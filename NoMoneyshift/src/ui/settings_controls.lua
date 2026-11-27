-- app/NoMoneyshift/src/ui/settings_controls.lua
-- Presentation module: controls shared by the settings windows, each bound
-- to a key of the persisted settings table.

local SettingsControls = {}

-- Slider look: visible track, wide accent-coloured handle and a border, so
-- it reads as a draggable control rather than a line of text.
local COLOR_TRACK = rgbm(0.22, 0.22, 0.22, 1)
local COLOR_TRACK_HOVER = rgbm(0.3, 0.3, 0.3, 1)
local COLOR_TRACK_ACTIVE = rgbm(0.35, 0.35, 0.35, 1)
local COLOR_GRAB = rgbm(0.2, 0.75, 0.35, 1)
local COLOR_GRAB_ACTIVE = rgbm(0.3, 0.95, 0.45, 1)
local GRAB_WIDTH = 16

local function pushSliderStyle()
    ui.pushStyleColor(ui.StyleColor.FrameBg, COLOR_TRACK)
    ui.pushStyleColor(ui.StyleColor.FrameBgHovered, COLOR_TRACK_HOVER)
    ui.pushStyleColor(ui.StyleColor.FrameBgActive, COLOR_TRACK_ACTIVE)
    ui.pushStyleColor(ui.StyleColor.SliderGrab, COLOR_GRAB)
    ui.pushStyleColor(ui.StyleColor.SliderGrabActive, COLOR_GRAB_ACTIVE)
    ui.pushStyleVar(ui.StyleVar.GrabMinSize, GRAB_WIDTH)
    ui.pushStyleVar(ui.StyleVar.FrameBorderSize, 1)
    ui.pushStyleVar(ui.StyleVar.FrameRounding, 3)
end

local function popSliderStyle()
    ui.popStyleVar(3)
    ui.popStyleColor(5)
end

--- Checkbox toggling a boolean setting.
-- @param settings table Persisted settings
-- @param label string
-- @param key string
function SettingsControls.toggle(settings, label, key)
    if ui.checkbox(label, settings[key]) then
        settings[key] = not settings[key]
    end
end

--- Labelled full-width slider; label above, value inside the track.
-- @param settings table Persisted settings
-- @param label string
-- @param id string ImGui id ("##name")
-- @param key string
-- @param min number
-- @param max number
-- @param format string Value format inside the track
-- @param step number Values snap to multiples of this
-- @return boolean True when it moved
function SettingsControls.slider(settings, label, id, key, min, max, format, step)
    ui.text(label)
    ui.setNextItemWidth(ui.availableSpaceX())
    pushSliderStyle()
    local value, moved = ui.slider(id, settings[key], min, max, format)
    popSliderStyle()
    if moved then settings[key] = math.floor(value / step + 0.5) * step end
    return moved
end

-- Context for the drop-down callback (defined once, not a closure per frame).
local choiceSettings, choiceKey, choiceOptions, choiceCurrent = nil, nil, nil, nil
local choiceChanged = false

local function drawChoiceOptions()
    for i = 1, #choiceOptions do
        local option = choiceOptions[i]
        if ui.selectable(option.label, option == choiceCurrent) and option ~= choiceCurrent then
            choiceSettings[choiceKey] = option.key
            choiceChanged = true
        end
    end
end

--- Labelled full-width drop-down picking one option's key.
-- @param settings table Persisted settings
-- @param label string
-- @param id string ImGui id ("##name")
-- @param key string
-- @param options table Array of { key, label }
-- @param current table The option matching settings[key]
-- @return boolean True when the choice changed
function SettingsControls.choice(settings, label, id, key, options, current)
    ui.text(label)
    ui.setNextItemWidth(ui.availableSpaceX())
    choiceSettings, choiceKey, choiceOptions, choiceCurrent = settings, key, options, current
    choiceChanged = false
    ui.combo(id, current.label, ui.ComboFlags.None, drawChoiceOptions)
    return choiceChanged
end

return SettingsControls
