![LightPad](images/banner.png)

# LightPad – Light Switching for RC Models on EdgeTX

**Author:** MisterCreators Custom MOCs · **Version:** 1.8 · **License:** GPLv2
Based on the LibGUI widget by Jesper Frickmann.

LightPad puts **8 touch buttons** on the screen of your radio. Each button switches **one output of a light module** in the model.

- Switch lights **by touch**, with the **radio's switches and buttons**, or both together
- **Automatic lights:** blinkers that cancel themselves after a turn or switch on when steering, brake light, reverse light
- **Double flash** for emergency vehicles: two phases A and B that always flash in turn
- **Combined tail / brake light:** an output glows dimmed together with another light and goes to full brightness when braking
- **Hazard button** that appears automatically when you have blinkers
- **Adjustable blink timing**, the same on the screen and on the light module
- **One receiver channel only:** all 8 outputs go to the light module as a serial signal on one normal channel (e.g. CH16)
- **Up to 6 light modules** with several widget copies
- **LightPad Editor:** change your buttons directly on the radio, with no PC needed

![LightPad in full screen](images/lightpad_fullscreen.png)

*Screenshots: rendered from the LightPad code with the EdgeTX default theme. On your radio, colours follow your theme.*

---

## Contents

1. [Requirements](#1-requirements)
2. [Files and installation](#2-files-and-installation)
3. [Setting up the model](#3-setting-up-the-model)
4. [Widget settings](#4-widget-settings)
5. [Using the buttons](#5-using-the-buttons)
6. [LightPad Editor](#6-lightpad-editor)
7. [Configuring your buttons by hand (configs.lua)](#7-configuring-your-buttons-by-hand-configslua)
8. [Automatic functions](#8-automatic-functions)
9. [More than one light module](#9-more-than-one-light-module)
9a. [Phone display (MC Brick Bridge)](#9a-phone-display-mc-brick-bridge)
10. [Troubleshooting](#10-troubleshooting)
11. [Signal format (for light module developers)](#11-signal-format-for-light-module-developers)

---

## 1. Requirements

- A radio with a **colour touchscreen** running **EdgeTX**
  - Tested with EdgeTX **2.12.1**
  - Older versions work with fewer widget settings (5 settings before 2.11, 10 on 2.11)
  - The LightPad Editor needs EdgeTX **2.11 or newer**
- A **free channel** on the receiver for the light module
- A **light module** that understands the LightPad signal (see [chapter 11](#11-signal-format-for-light-module-developers)). Arduino sketches are in the [`LightModule`](LightModule/) folder.
  - Recommended: light module firmware **1.6** ([`LightModule_V1.6`](LightModule/LightModule_V1.6/)).
  - The double flash (`flashA` / `flashB`) needs firmware **1.6** and `lpout.lua` **1.6**. Older firmware blinks these outputs normally.
  - Firmware **1.5** and newer also works reliably with AFHDS2A receivers (automatic calibration of the channel range).
  - Dimmed outputs (`dimWith`, e.g. the combined tail / brake light) need firmware **1.3** or newer. Older firmware keeps a dimmed output off.
  - The blink timing from the config needs firmware **1.4**. Older firmware blinks with its fixed 0.5 s / 0.5 s.
  - Everything else works with every firmware version.

---

## 2. Files and installation

Copy the files to the SD card of your radio:

```
/WIDGETS/LightPad/main.lua
/WIDGETS/LightPad/loadable.lua
/WIDGETS/LightPad/libgui.lua
/WIDGETS/LightPad/configs.lua
/WIDGETS/LightPad/functions.lua
/WIDGETS/LightPad/output.lua
/SCRIPTS/MIXES/lpout.lua
/SCRIPTS/TOOLS/LPEdit.lua        (optional: LightPad Editor)
```

| File | What it does | Edit it? |
|------|--------------|----------|
| `configs.lua` | Your buttons: names, functions, settings | **Yes**, with the editor or by hand |
| `functions.lua` | What a button does (blinkers, brake light …) | For experts |
| `main.lua` | Widget settings and loading | No |
| `loadable.lua` | The widget itself: touch, switches, screen | No |
| `libgui.lua` | Library for the touch buttons | No |
| `output.lua` | Hands the button states to the mix script | No |
| `lpout.lua` | Mix script, creates the serial signal on the channel | No |
| `LPEdit.lua` | LightPad Editor tool | No |

> **Note:** The widget creates a file `names.cfg` in its folder by itself. Don't delete it while the radio is running.

**Restart the radio** after copying the files.

---

## 3. Setting up the model

### Step 1 – Activate the mix script
**Model settings → Custom scripts** (Lua mixer scripts) → choose a free slot → select **`lpout`**.
The script has the outputs **LP1 to LP6**, one for each LightPad widget.

### Step 2 – Add the widget
Long press on the main screen → set up the screen / widgets → choose a zone → select **LightPad**.

The zone shows a small overview of all buttons. Select the widget and open it in **full screen** to use the touch buttons. The button at the top right of the full screen view closes it again.

![LightPad as a small widget in a zone](images/lightpad_widget.png)

*The widget in a zone: buttons that are on are highlighted.*

### Step 3 – Widget settings
Open the widget settings (in the widget setup). See [chapter 4](#4-widget-settings) for all settings. The most important one:

> **Output Channel** = the channel the light module is connected to (e.g. `16`)

### Step 4 – Check the mixer line
Open the widget in full screen. The status is shown at the top right of the header:

| Message | Meaning |
|---------|---------|
| `Mixer: added` | The widget created the mixer line on the channel. |
| `Mixer: ok` | The mixer line already exists. |
| `Mixer: CHn in use` | The channel already has other mixer lines. Use an empty channel or delete the lines on it. |
| `Mixer: no lpout` | The mix script was not found. Check step 1. |
| *(no message)* | The Output Channel is 0 (off) or `autoMixer` is false. |

You can also create the mixer line yourself: channel = Output Channel, source = `LP1`, weight 100 %.

### Step 5 – Leave the Output Channel at default values
On the **Outputs** page: limits **−100 % / +100 %**, no subtrim, not inverted, no curve.
Otherwise the light module can't decode the signal.

### Step 6 – Check it
In the **channel monitor**, the Output Channel jumps quickly between several values all the time. That's the serial signal, so it's correct.

---

## 4. Widget settings

| Setting | Description |
|---------|-------------|
| **Config** | Which configuration from `configs.lua` is used (1–10). ⚠️ **Restart the radio after changing it.** The widget shows "restart radio" until then, because EdgeTX builds the names of the settings below only at startup. |
| **\<Button\> Src** | One setting per button, named after the button (e.g. "Licht Src"). Select the switch that switches the button, together with its position (see below). |
| **\<Hazards\> Src** | Switch for the hazard button. Only shown when the config has blinkers. |
| **\<Driving\> Src** | Throttle channel or stick of the model (e.g. CH1). Only shown when a button uses the brake or reverse light. |
| **\<Steering\> Src** | Steering channel or stick of the model (e.g. CH2). Only shown when a button uses a blinker. |
| **Output Channel** | Channel for the light module (1–32, 0 = off). |

**Choosing a switch position:**

| Choice | Button reacts to |
|--------|------------------|
| `SB↑` / `SB-` / `SB↓` | exactly this position |
| `!SB↑` | inverted: active when SB is **not** up |

Logical switches and function switches work too. Two buttons can share one 3-way switch (e.g. `SB↑` and `SB↓`).

> **Note:** EdgeTX stores setting values by their position in the list. When a config change shows different settings, values can move to the wrong setting. **Check all settings after changing the config and restarting.**

![Config changed, restart notice in the header](images/lightpad_restart.png)

*After changing the Config setting, the header shows a restart notice until the radio is restarted.*

---

## 5. Using the buttons

### Touch screen
- **Tap** a button to switch it on, tap again to switch it off.
- Buttons that are on are highlighted. Blinker and hazard buttons blink.

![Config with eight plain light buttons](images/lightpad_config3.png)

*A config with eight normal lights. Buttons that are on are shown in the "on" colour.*

### Full screen and App Mode
- **Normal widget slot:** select the widget (tap and hold) and choose **Full screen**. Swiping left or right, the close button, or a long press on RTN / EXIT closes full screen again.
- **App Mode (EdgeTX 2.11+):** on a screen with the layout "App Mode", LightPad always shows the full screen buttons.
  - EdgeTX only passes touch to the widget after a **long press** on the screen (the widget gets the "focus").
  - While it has the focus, you can't swipe to other screens. To give the focus back, **swipe left or right** on the LightPad, **tap the close button** at the top right, or **long press RTN / EXIT**.

![LightPad in App Mode](images/lightpad_appmode.png)

*App Mode: the title moves to the right to make room for the EdgeTX button, and the close button only appears when the widget has the focus.*

### Radio switches and buttons (auto detection)
LightPad detects by itself how a switch is used:

| How you use it | What happens |
|----------------|--------------|
| **Tapped quickly** (less than 1 s) | The button toggles like a push button: one tap on, next tap off |
| **Held longer** than 1 s | The button follows the switch: on while the switch is in the position, off when it leaves it |
| **Already in position** when the radio starts | Follows the switch |

- Works for push buttons, 2-way and 3-way switches.
- The **middle position** of a 3-way switch only counts after 0.15 s, so flipping from up to down doesn't trigger a "middle" button.
- **Touch and switches work together:** you can switch on with the switch and off by touch, and the other way round.

After power on, all buttons are off. Switches that are in their position switch their buttons on again right away.

---

## 6. LightPad Editor

The LightPad Editor is a tool for changing your buttons **directly on the radio**, without a PC or a text editor. Each button is a block, edited with text fields, dropdowns and toggles.

### Install and start
1. Copy `LPEdit.lua` to `/SCRIPTS/TOOLS/` on the SD card.
2. Start it via **SYS → Tools → LightPad Editor**.
3. If you have several LightPad widgets (LightPad, LightPad2 …), choose the one to edit.

![LightPad Editor, widget list](images/editor_widgets.png)

Requires EdgeTX **2.11 or newer**.

**Language:** the **DE** / **EN** button (widget list and next to *Save*) switches the editor and the widget between German and English (1.8). The setting is shared with all MisterCreators programs (`/SCRIPTS/mclang.txt`); the widget takes it over after a radio restart.

### What's on the screen (top to bottom)

**Close button (top right)**
- Exits the editor. With unsaved changes, it asks first. RTN does the same.

**Save / Reload / Widgets**
- **Save** writes `configs.lua`. The header shows **"not saved"** while you have changes.
- **Reload** throws away your changes and loads the file again.
- **Widgets** goes back to the widget list. Only shown when you have several LightPad widgets.

![LightPad Editor, top of the page](images/editor_top.png)

**Widget**

| Field | Control | Meaning |
|-------|---------|---------|
| Stream (LPn) | number field | Stream number 1–6 (see [chapter 9](#9-more-than-one-light-module)) |
| Auto mixer | toggle | The widget creates the mixer line by itself |
| Show advanced | toggle | Shows the extra *src / mode / pos* fields (not saved, only for the editor view) |

**Configuration**
- **Config** dropdown: choose the config to edit.
- **New** adds a config with 8 lights, **Copy** duplicates the current one, **Delete** removes it (asks first).
- **Name**: title shown on the widget.
- **Hazards / Driving / Steering name**: names of these settings. Only shown when a button in the config needs them.
- **Brake light time**: how long the automatic brake light stays on (0.3 s … 5 s, default 1 s). Only shown when the config has a `brake` button.
- **Blink on time / Blink off time**: blink timing of the blinkers and hazards (0.2 s … 1.5 s each, default 0.5 s). The screen and the light module use the same timing. Only shown when the config has blinkers.
- **Blinker on at steering / Blinker off delay**: for blinkers in the mode *on when steering*: how far you have to steer to switch the blinker on (10 … 50 %, default 30 %) and how long it stays on after steering back (0 … 2 s, default 0.5 s). Only shown when a blinker uses this mode.
- **Flash time / Double flash period**: length of one flash (0.03 … 0.1 s, default 0.05 s) and time from one double flash to the next (0.5 … 2 s, default 0.8 s). Only shown when the config has `flashA` / `flashB` buttons.

<p>
  <img src="images/editor_config.png" alt="Configuration section" width="49%">
  <img src="images/editor_timing.png" alt="Names and timing" width="49%">
</p>

**Button blocks:** one block per button (button 1 = output 1):

![Button block in the LightPad Editor](images/editor_button.png)

| Field | Control | Meaning |
|-------|---------|---------|
| Title | text field | Text on the button and name of its switch setting |
| Function | dropdown | `none`, `blinkerL`, `blinkerR`, `brake`, `flashA`, `flashB`, `reverse` or your own functions |
| Automatic | toggle | The function switches the button by itself (only for functions that support it). For `flashB`: follows the `flashA` buttons |
| Automatic (blinkers) | dropdown | `off`, `off after turn` (cancels itself after a turn) or `on when steering` (switches on when steering, see [chapter 8](#8-automatic-functions)) |
| Invert direction | toggle | The light reacts to the wrong direction? Flip it here |
| Dimmed with | dropdown | `off` or another button: while that button is on, this output is dimmed (see [chapter 8](#combined-tail--brake-light)) |
| Momentary | dropdown | off, 0.2 s … 10 s: the button switches off by itself after this time |
| Switch mode | dropdown | `auto`, `toggle` (push button) or `follow` (switch) |
| Src / Src position | advanced | Switch set in the file instead of the widget settings |

- **Up / Down** move a button. This also changes its output number. "Dimmed with" links to it are updated automatically.
- **Del** removes a button. **+ Add button** adds one (max. 8).

<p>
  <img src="images/editor_dropdown.png" alt="Function dropdown" width="49%">
  <img src="images/editor_advanced.png" alt="Advanced fields" width="49%">
</p>

*Left: choosing a function. Right: with* Show advanced *on, the Src fields appear at the end of each block.*

### Saving
- The old file is kept as **`configs.bak`** in the widget folder.
- The editor checks the new file. If it doesn't load, the old file is put back and an error is shown.
- **Restart the radio** afterwards, like after any change to `configs.lua`.
- All settings are kept, including ones the editor doesn't show. **Comments you wrote yourself** in `configs.lua` are not kept. The editor writes a standard header instead.

> **Note:** Deleting or moving a config changes the numbers of the configs after it. Check the **Config** setting of your widgets afterwards.

<p>
  <img src="images/editor_unsaved.png" alt="Unsaved changes" width="32%">
  <img src="images/editor_confirm.png" alt="Leave without saving" width="32%">
  <img src="images/editor_saved.png" alt="Saved" width="32%">
</p>

*Left: the header shows "not saved" and Save becomes active. Middle: closing with unsaved changes asks first. Right: after saving.*

---

## 7. Configuring your buttons by hand (configs.lua)

> The [LightPad Editor](#6-lightpad-editor) is the easiest way. This chapter is for editing the file with a text editor.

`configs.lua` contains up to **10 configurations**. Each has a name and up to **8 buttons**:

```lua
{
    name = "LightPad",
    hazards  = { title = "Hazards" },
    driving  = { title = "Throttle" },
    steering = { title = "Steering" },
    timing   = { brake = 100, blinkOn = 40, blinkOff = 40 },
    buttons = {
        { title = "Blinker L", func = "blinkerL", auto = true },
        { title = "Blinker R", func = "blinkerR", auto = true },
        { title = "Light" },
        { title = "Brakelight", func = "brake", auto = true, dimWith = 3 },
        -- ...
    },
},
```

Button 1 is output 1 of the light module, button 2 is output 2, and so on.

### Settings per button
Only `title` is required.

| Key | Description | Example |
|-----|-------------|---------|
| `title` | Text on the button and name of its switch setting | `title = "Light"` |
| `func` | Function of the button: `"blinkerL"`, `"blinkerR"`, `"brake"`, `"reverse"`, `"flashA"`, `"flashB"` (see [chapter 8](#8-automatic-functions)) or your own | `func = "brake"` |
| `auto` | `true` = the function switches the button automatically. Blinkers: `true` = off after a turn, `"steer"` = on when steering. `flashB`: `true` = follows the `flashA` buttons | `auto = "steer"` |
| `invert` | `true` = flips the driving and steering direction for this button | `invert = true` |
| `dimWith` | Number of another button: while that button is on and this one is off, the output is dimmed | `dimWith = 3` |
| `taster` | Momentary button: switches off by itself after this time, in 1/100 s | `taster = 100` (1 s) |
| `mode` | Forces the switch behaviour: `"toggle"` = always like a push button, `"follow"` = always like a switch | `mode = "toggle"` |
| `src`, `pos` | Switch set in the file instead of the widget settings. Only used when the widget setting is empty. `pos` = `"up"`, `"mid"` or `"down"` (default) | `src = "sh", pos = "down"` |

### Settings per config

| Key | Description |
|-----|-------------|
| `name` | Title shown on the widget |
| `hazards` | `{ title = "..." }` name of the hazard button (and its setting). Also accepts `src`, `mode`, `pos` |
| `driving` | `{ title = "..." }` name of the throttle setting. Also accepts `src` |
| `steering` | `{ title = "..." }` name of the steering setting. Also accepts `src` |
| `timing` | Times of the automatic functions, all in 1/100 s: `brake` = time the brake light stays on (default 100 = 1 s), `blinkOn` / `blinkOff` = on and off time of the blinkers and hazards (default 50 = 0.5 s each, max. 255), `steerOn` = steering in % that switches a blinker in mode `"steer"` on (default 30), `steerHold` = time it stays on after steering back (default 50 = 0.5 s), `flashOn` = time of one flash of the double flash (default 5 = 0.05 s, max. 63), `flashPeriod` = time from one double flash to the next (default 80 = 0.8 s, max. 254) |

### Settings for the whole file (at the top)

| Key | Description |
|-----|-------------|
| `stream` | Number of the signal (1–6). Each widget copy needs its own number (see [chapter 9](#9-more-than-one-light-module)) |
| `autoMixer` | `true` = the widget creates the mixer line by itself, `false` = you create it yourself |

### Rules for editing
- Keep all **commas, quotes and brackets**, or the widget won't load.
- Save the file as **UTF-8**.
- **Restart the radio** after copying the file to the SD card.

---

## 8. Automatic functions

| Function | What it does | Needs |
|----------|--------------|-------|
| **Blinkers** (`blinkerL` / `blinkerR`) | Blink on the screen while on. With `auto = true` (editor: *off after turn*) they switch off by themselves after a turn: steer in the blinker's direction, steer back to center, and the blinker goes off, like in a car. With `auto = "steer"` (editor: *on when steering*) the blinker switches **on** as soon as you steer further than **Blinker on at steering** (default 30 %) in its direction, and off again **Blinker off delay** (default 0.5 s) after the steering came back below half of that. The blink timing is set with **Blink on / off time** in the editor (`timing.blinkOn` / `blinkOff`). | Steering setting |
| **Double flash** (`flashA` / `flashB`) | Flashers of emergency vehicles: two short flashes, then a pause. All `flashB` outputs flash exactly in between the `flashA` outputs, also when A and B are switched with different buttons (e.g. front flashers on A, roof flashers on B). When a `flashB` button uses the same switch as a `flashA` button, it follows that button automatically, so one switch turns on both in turn. For touch only, set **Automatic** on the `flashB` button and it follows the `flashA` buttons. Timing: **Flash time** and **Double flash period** in the editor. | Light module firmware 1.6 |
| **Hazards** | Appears automatically next to the blinkers as soon as a config has a blinker (the blinkers become half as wide). It is **not** one of the 8 outputs. It switches both blinkers on, and when it's switched off the blinkers go back to what they were before. | – |
| **Brake light** (`brake`) | With `auto = true` it lights up for 1 s (**Brake light time** in the editor, `timing.brake` in the file) when the throttle goes back to neutral, or from forward directly into reverse. Throttle again switches it off immediately. | Driving setting |
| **Reverse light** (`reverse`) | With `auto = true` it's on while the throttle is pushed backwards. | Driving setting |

![Hazards on, both blinkers blinking](images/lightpad_hazards.png)

*Hazards on: both blinkers and the hazard button blink.*

- If a light reacts to the wrong direction, set **`invert = true`** on that button.
- The automatic functions only act when their condition **changes**, so you can still switch these lights by touch or switch at any time.

### Combined tail / brake light
One lamp works as tail light and brake light: set **Dimmed with** on the brake light button to the button of the normal light (`dimWith = <button number>` in the file).

| Normal light | Brake light button | Output |
|--------------|--------------------|--------|
| off | off | off |
| on | off | **dimmed** |
| any | on (braking) | **full brightness** |

- On the screen, a dimmed button shows a bar in the "on" colour at its bottom edge.

<p>
  <img src="images/lightpad_dimmed.png" alt="Brake light dimmed with the light" width="49%">
  <img src="images/editor_button7.png" alt="Dimmed with set in the editor" width="49%">
</p>

*Left: Light is on, so the brake light output is dimmed (bar at the bottom). Right: the setting in the editor.*
- This works with any button, not only the brake light, e.g. side markers that glow with the headlights.
- Needs the light module firmware **1.3**. The brightness is set with `DIM_DUTY` at the top of the sketch (1–254, default 40). The eye sees LEDs much brighter than the on time suggests: 128 (half the on time) already looks almost fully bright, and 40 looks like about a third of full brightness.

### Your own functions (for experts)
In `functions.lua` you can program what a button does. Each function can have:

| Field | When it runs |
|-------|--------------|
| `auto(ctx)` | Automatic control (with `auto = true`): return `true` = on, `false` = off, `nil` = leave it |
| `onOn(ctx)` | Once when the button turns on |
| `onOff(ctx)` | Once when the button turns off |
| `whileOn(ctx)` | Every cycle while the button is on |
| `blink` | `true` = blinks on screen and is sent as "blinking" to the light module |
| `needs` | `{ "drive" }` and/or `{ "steer" }`, which shows the matching widget settings |

The description and an example are at the top and bottom of `functions.lua`. Use your function with `func = "<name>"` in `configs.lua`. It also appears in the Function dropdown of the LightPad Editor.

---

## 9. More than one light module

Each light module has 8 outputs and needs its own LightPad widget. **Up to 6 widgets** are possible.

1. Copy the folder `/WIDGETS/LightPad/` to e.g. `/WIDGETS/LightPad2/`.
2. In `LightPad2/main.lua`, change the name to the folder name:
   ```lua
   local name = "LightPad2"
   ```
3. In `LightPad2/configs.lua`, set a different stream and set up the buttons of this light module. The LightPad Editor can do this too.
   ```lua
   stream = 2,
   ```
4. Restart the radio and add the **LightPad2** widget to a screen.
5. In its widget settings, choose a different **Output Channel**.

The mix script `lpout.lua` is only needed **once**. It serves all widgets (stream 1 = output `LP1`, stream 2 = `LP2`, …).

---

## 9a. Phone display (MC Brick Bridge)

With an MC Brick Bridge (firmware 2.7 or newer) and its Lua function script **BBData** (1.1 or newer), the LightPad buttons also appear on the phone page of the bridge: same names, same states (on, blinking, dimmed), and a tap on the phone works like a tap on the widget. Nothing else has to be set up in the widget.

How it works:
- The widget writes its buttons to `/WIDGETS/<widget name>/remote.txt` (model name, stream, button titles) when it starts or its settings change. BBData reads the file of the active model.
- The button states come from the shared memory the widget already fills for `lpout.lua`. Shm var 2n-1 bit 30 also holds the hazard button (1.7, `lpout.lua` ignores it).
- A tap on the phone arrives as shm var 16 = `seq * 256 + stream * 16 + button` (button 9 = hazards). The widget of that stream applies it like a tap on the screen.

---

## 10. Troubleshooting

| Problem | Solution |
|---------|----------|
| **Widget doesn't appear in the widget list** | Check the folder structure ([chapter 2](#2-files-and-installation)). The folder name must be the same as `local name` in `main.lua`. A typing error in `configs.lua` stops the widget from loading, so check the commas and brackets of your last change. |
| **`Mixer: no lpout`** | `lpout` isn't selected under Custom scripts ([chapter 3](#3-setting-up-the-model), step 1). Or create the mixer line yourself: source `LP<stream>`, weight 100 %. |
| **`Mixer: CHn in use`** | The Output Channel already has mixer lines. Choose an empty channel. |
| **Setting names don't fit the buttons** | Restart the radio after changing Config or editing `configs.lua`. |
| **A switch does the wrong thing** | Check the position in the switch setting (↑ - ↓) and the `!` (inverted). Force the behaviour with `mode = "toggle"` or `mode = "follow"`. |
| **Brake / reverse light / blinker don't switch automatically** | Is `auto = true` set on the button? Is the driving / steering setting selected? If it reacts to the wrong direction, set `invert = true`. |
| **Light module blinks with a different timing than the screen** | The light module needs firmware 1.4 ([chapter 1](#1-requirements)) and the mix script `lpout.lua` 1.5. After switching on, the new timing reaches the module within about 1 s. |
| **Dimmed output stays off** | The light module needs firmware 1.3 ([chapter 1](#1-requirements)). Check that the button set in "Dimmed with" is on. |
| **Dimmed light too bright / too dark** | Change `DIM_DUTY` in the light module sketch (1–254) and upload it again. |
| **The light module doesn't react** | Is the Output Channel at default values ([chapter 3](#3-setting-up-the-model), step 5)? The channel must jump quickly in the channel monitor. Check the receiver channel and that the light module has power. |
| **LightPad Editor shows "could not be loaded"** | `configs.lua` has an error. Fix it on the PC or restore `configs.bak`. |
| **LightPad Editor: "new file did not load"** | The old file was restored automatically. Please report what you changed. |

---

## 11. Signal format (for light module developers)

The full description is at the top of [`SCRIPTS/MIXES/lpout.lua`](SCRIPTS/MIXES/lpout.lua). In short:

| Part | Description |
|------|-------------|
| **Symbol** | A channel level, held for 50 ms |
| **SYNC** | Lowest level (−100 %, about 988 µs), starts a state frame |
| **MARK** | Level −876 (about 1062 µs, between SYNC and symbol 0), starts a settings frame |
| **Data symbol** | 16 levels: `-800 + value * 120` (about 1100 µs to 2000 µs, about 59 µs apart). **Bit 3** is a toggle bit that alternates from symbol to symbol, so two symbols in a row never have the same level: decode on every level change. **Bits 0–2** are data. |
| **Frame** | SYNC or MARK, 6 data symbols (18 bits), 1 checksum symbol (XOR of the 6 data values) |
| **State frame** | 2 bits per output, output 1 first, plus 2 zero bits at the end |
| **Settings frame** | 2 bit type + 16 bits. Type 0 = blink timing: 8 bit on time + 8 bit off time, in 10 ms units. Type 1 = double flash timing: 8 bit flash time + 8 bit period, in 10 ms units. Type 2 = double flash outputs: 8 bit mask of the flash outputs + 8 bit mask of the outputs in phase B (output 1 = highest bit). Type 3 is reserved. |
| **Timing** | Frames are sent continuously, a settings frame after every 4 state frames (the settings types take turns) and right after a setting changed. A state change restarts the frame right away. |

Settings frames don't start with a SYNC, so firmware before 1.4 sees the MARK as an invalid level and ignores the whole frame.

**Output states:**

| Value | State |
|-------|-------|
| 0 | off |
| 1 | on |
| 2 | blinking |
| 3 | dimmed |

"Blinking" is sent for buttons with a blink function (blinkers, hazards, double flash). The light module blinks the output by itself, so it keeps blinking in step even though a frame takes about 0.4 s. A blinking output that is marked in settings type 2 gives a double flash instead (firmware 1.6): flash, pause, flash, then off for the rest of the period; phase B runs half a period behind phase A.

"Dimmed" is sent for a button that is off while its `dimWith` button is on. Firmware 1.3 runs a dimmed output with PWM (Timer2, about 488 Hz, `DIM_DUTY`). Older firmware treats state 3 as off.
