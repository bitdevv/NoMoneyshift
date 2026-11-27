# NoMoneyshift

An Assetto Corsa Custom Shaders Patch (CSP) Lua app that shows the current gear and a tachometer, and tells you when to shift based on the car's actual power band and gear ratios. Separate windows add a dyno sheet, a g-force spider graph and a pedal trace with ABS and per-wheel lockup lanes.

## Features

1. **Gear** — large readout in the centre of the tachometer (`N` / `R` / number).
2. **Tachometer** — arc gauge up to the limiter with a red zone.
3. **Optimal upshift** (flashing green, `SHIFT UP`) — the next gear gives more wheel torque at the same road speed. If it never does before the limiter, the cue fires at the limiter.
4. **Safe downshift** (steady blue, `DOWN OK`) — after the downshift, the lower gear stays below the safe rev ceiling (95% of the limiter).
5. **Optimal downshift** (flashing amber, `SHIFT DOWN`) — the lower gear accelerates harder and is still within the safe range.
6. **Turbo boost** — orange inner ring inside the rev arc with the boost value below (turbocharged cars only), scaled to the car's `DISPLAY_MAX_BOOST` or, if unset, its modelled peak boost.
7. **Shift arrows** — an arrow beside the gear (left = down, right = up) takes the cue colour, for a glanceable cue. The gear and rev needle take the cue colour too.
8. **Readouts** — speed (km/h or mph) under the gear; the bottom row of the gauge shows rpm (left), speed unit (centre) and boost (right).

The window is fully transparent; its background and title bar fade in only on hover, together with an **Auto shift** quick toggle in the bottom-left corner. It is resizable and the whole gauge scales with the window. If car data cannot be read, a status message is shown below the gauge instead of the cue text.

### Settings
The settings button in the title bar opens a tabbed settings window (Display / Shift cues / Auto shifter; saved between sessions via CSP storage):
* Safe downshift ceiling — 85–100% of the limiter (default 95%)
* Flash optimal shift cues on/off
* Show cue text below the gauge on/off
* Speed in mph instead of km/h
* Show the turbo ring on/off
* Show the rpm number, boost number and speed unit on/off (each separately)
* **Auto shift** (off by default, Auto shifter tab) — the app shifts for you: up at the optimal upshift point while on the throttle (≥ 50%), down at the optimal downshift point (never on a merely "safe" one). The settings window shows why it is idle when it cannot act (e.g. AC's own gearbox assist is on, or CSP refused the controls override). Uses CSP's controls override (`gearUp` / `gearDown`), which does not invalidate laps. It stands down while AC's own automatic gearbox assist is on, and only runs while the app window is open. If an H-shifter is the active input, auto shift switches it off (`[SHIFTER] ACTIVE = 0` in `cfg/controls.ini`, then reloads controls, like the comfy shifter app) and turns it back on when auto shift is disabled or the app window is closed. To keep the revs off the limiter, auto shift caps upshifts at a configurable fraction of the limiter (default 98.5%) and requests upshifts slightly early while revs rise (shift lead, default 100 ms); both only apply while auto shift is on, so manual cues keep the true optimum.
* Show lap average speed (top-left corner, off by default) — time-weighted over the current lap, resets when a new lap starts
* Show current lap time (top-right corner, `mm:ss.t`, off by default)
* **Reset to defaults** button restores every setting on all tabs (and gives the H-shifter back if auto shift had switched it off)

The green band on the arc is the current gear's optimal rpm window; the markers show the upshift (green), safe downshift (blue) and optimal downshift (amber) points.

### G-force window

A separate **NoMoneyshift G-Force** window draws a 12-spoke spider graph of the highest combined g reached in each direction (up = accelerating, down = braking, sides = lateral), from CSP's local car acceleration smoothed over ~0.1 s so kerb and contact spikes do not count. Like the main window it is fully transparent; its background, title bar and a **Reset** button show only on hover. The scale starts at the **Default max g** setting (1.3 g, settings button in the title bar) and grows to the next 0.5 g step once a record goes past it. A yellow dot shows the live g.

A separate **NoMoneyshift Pedals** window draws a scrolling trace of the handbrake (white), clutch (blue), brake (red) and throttle (green) with live bars on the right, lined up with the graph, and their percentages above. While ABS is acting, the brake line and brake bar turn amber and an **ABS** lane under the trace fills in (the lane shows only when the car has ABS switched on). Four lanes below it, **FL / FR / RL / RR**, fill pink wherever that wheel locked: its tyre surface turning under 70 % of its road speed (along the wheel's heading) above 3 m/s. The lane labels light up while the flag is live. ABS and lockups stay lit for a short time after they were last detected (**ABS & lockup smoothing**, 30 ms by default, up to 200 ms, 0 = raw signal), so ABS pulses and a wheel hovering at the threshold show as one steady event instead of flickering. The window's settings set the history length (5 s by default) and the smoothing, and can hide the handbrake and the lockup lanes.

### How shift points are computed

Car data is read once when the window opens: `engine.ini` (limiter, `POWER_CURVE`, `TURBO_n`), the power curve LUT, and `drivetrain.ini` (`GEARS`). `data.acd` cars work too. Wheel force in gear *g* is proportional to `torque(rpm) × ratio[g]` (final drive and tyre radius are the same for all gears and cancel out). Turbo boost is modelled at full throttle as `MAX_BOOST × min(1, (rpm / REFERENCE_RPM)^GAMMA)`, capped by `WASTEGATE`. Setup-adjusted gear ratios are picked up from live physics once per second.

---

## Installation

Requires **Assetto Corsa** with **Custom Shaders Patch (CSP)** v0.2.0 or newer.

1. Download `NoMoneyshift-<version>.zip` from the [Releases](../../releases) page.
2. Extract it into `assettocorsa\apps\lua\`, so that you end up with `assettocorsa\apps\lua\NoMoneyshift\manifest.ini`.
3. Enable **NoMoneyshift** in **Content Manager > Settings > Assetto Corsa > Apps**, then open its windows from the CSP apps sidebar in-game.

To update, delete the old `NoMoneyshift` folder and extract the new zip. Your settings are stored separately and are kept.

## License

[MIT](LICENSE)
