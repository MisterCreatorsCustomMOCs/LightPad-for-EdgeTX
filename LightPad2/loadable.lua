---------------------------------------------------------------------------
-- LightPad                                                               --
--                                                                       --
-- Author:  MisterCreators Custom MOCs                                   --
-- Original Author:  Jesper Frickmann                                    --
-- Date:    14.12.2026                                                   --
-- Version: 1.8                                                          --
--                                                                       --
-- Copyright (C) EdgeTX                                                  --
--                                                                       --
-- License GPLv2: http://www.gnu.org/licenses/gpl-2.0.html               --
--                                                                       --
-- This program is free software; you can redistribute it and/or modify  --
-- it under the terms of the GNU General Public License version 2 as     --
-- published by the Free Software Foundation.                            --
--                                                                       --
-- See the GNU General Public License for more details.                  --
---------------------------------------------------------------------------
local version = "1.8"

-- Language (de / en): set in the LightPad Editor or any other MisterCreators program
local lang = "en"
do
	local f = io.open("/SCRIPTS/mclang.txt", "r")
	local l
	if f then
		l = string.match(io.read(f, 64) or "", "lang=(%a%a)")
		io.close(f)
	end
	if l == "de" or l == "en" then
		lang = l
	elseif getGeneralSettings then
		local ok, gs = pcall(getGeneralSettings)
		if ok and gs and type(gs.language) == "string" and string.lower(string.sub(gs.language, 1, 2)) == "de" then
			lang = "de"
		end
	end
end
local DE = {
	["Hazards"] = "Warnblinker", ["Version: "] = "Version: ", ["Mixer: "] = "Mischer: ",
	["Config changed:"] = "Konfig geändert:", ["restart radio for settings"] = "Funke neu starten",
	["Restart radio!"] = "Funke neu starten!",
	["off"] = "aus", ["no lpout"] = "lpout fehlt", ["ok"] = "ok", ["added"] = "angelegt", [" in use"] = " belegt",
}
local function T(s)
	if lang == "de" then return DE[s] or s end
	return s
end

-- This code chunk is loaded on demand by the LibGUI widget's main script
-- when the create(...) function is run. Hence, the body of this file is
-- executed by the widget's create(...) function.

-- zone, options and the shared table of the main script were passed as arguments to chunk(...)
local zone, options, shared = ...
local configs   = shared.configs     -- configs.lua
local functions = shared.functions   -- functions.lua
local output    = shared.output      -- output.lua
local srcNames  = shared.srcNames    -- names of the source options

-- Miscellaneous constants
local HEADER = 40
local WIDTH  = 225
local HEIGHT = 50
local COL1   = 10
local COL2   = 130
local COL3   = 245
local COL4   = 370
local TOP    = 48
local LEFT   = 9
local ROW    = 56
local ROWS   = 4              -- buttons per column
local COLS   = { COL1, COL3 } -- x position of the button columns
local GAP    = 5              -- space between a half width blinker and the hazard button
local OUTPUT_BUTTONS = 8      -- buttons sent to the light module
local HAZARD = OUTPUT_BUTTONS + 1 -- index of the hazard button, shown when a config has blinkers
local HOLD_TIME = 100         -- 10ms ticks; inputs held longer than this are treated as switches
local MID_SETTLE = 15         -- 10ms ticks a switch must stay in mid, so passing through it is ignored
local MIXER_RETRY = 200       -- 10ms ticks between attempts to find the lpout mix script
local MIXER_TRIES = 15        -- attempts before giving up (the mix script may load after the widget)
local BLINK_DEFAULT = 50      -- 10ms ticks blink on / off time without timing.blinkOn / blinkOff
local FLASH_ON_DEFAULT = 5    -- 10ms ticks double flash time without timing.flashOn
local FLASH_PERIOD_DEFAULT = 80 -- 10ms ticks double flash period without timing.flashPeriod

-- The widget table will be returned to the main script
local widget = { }

-- Load the GUI library through the loader of the main script
local libGUI = shared.loadGUI()

-- Button states. The index - 1 is the value sent to the light module (2 bits, so max. 4 states).
-- To add a state, append an entry here; tapping a button cycles through all states.
local STATES = {
	{ name = "OFF", bg = libGUI.colors.focus,  fg = libGUI.colors.primary2, border = libGUI.colors.active },
	{ name = "ON",  bg = libGUI.colors.active, fg = libGUI.colors.primary3, border = libGUI.colors.focus },
}
local STATE_OFF = 1
local STATE_ON  = 2

-- Look of an OFF button that is sent as dimmed (dimWith), not one of the tap states
local DIM_STYLE = { bg = libGUI.colors.focus, fg = libGUI.colors.primary2, bar = libGUI.colors.active }

-- Instantiate a new GUI object
local gui = libGUI.newGUI()

-- Make a minimize button from a custom element
local custom = { }

function custom.draw(focused)
	lcd.drawRectangle(LCD_W - 34, 6, 28, 28, libGUI.colors.primary2)
	lcd.drawFilledRectangle(LCD_W - 30, 19, 20, 3, libGUI.colors.primary2)
	if focused then
		custom.drawFocus(LCD_W - 30, 6, 26, 26, libGUI.colors.focus)
	end
end

-- Only a tap on the button itself (libGUI turns it into ENTER) or EXIT closes. Other touch events,
-- like lifting the finger after the long press that gave the focus, must not close.
function custom.onEvent(event, touchState)
	if event == EVT_VIRTUAL_ENTER or event == EVT_VIRTUAL_EXIT then
		if not touchState or custom.covers(touchState.x, touchState.y) then
			lcd.exitFullScreen()
		end
	end
end

gui.custom(custom, LCD_W - HEADER, 0, HEADER, HEADER)

-- Position of an output button slot on the screen
local function slotPos(i)
	local col = math.floor((i - 1) / ROWS)
	local row = (i - 1) % ROWS
	return COLS[col + 1], TOP + row * ROW, col, row
end

-- State buttons 1-8 plus the hazard button; titles, inputs and layout are assigned in applyOptions()
local buttons = { }
for i = 1, HAZARD do
	local x, y = slotPos(math.min(i, OUTPUT_BUTTONS))
	buttons[i] = gui.stateButton(x, y, WIDTH, HEIGHT, "", STATE_OFF, STATES)
end
local hazardButton = buttons[HAZARD]

local function getConfig()
	return configs[options.Config] or configs[1]
end

local function isBlinker(bc)
	return bc and (bc.func == "blinkerL" or bc.func == "blinkerR")
end

-- Configuration of the hazard button: only when the config has a blinker.
-- Optional per config: hazards = { title = "...", src = "...", mode = "...", pos = "..." }
local function hazardConfig(cfg)
	for i = 1, OUTPUT_BUTTONS do
		if isBlinker(cfg.buttons[i]) then
			local hz = cfg.hazards or { }
			return { title = hz.title or T("Hazards"), func = "hazards", src = hz.src, mode = hz.mode, pos = hz.pos }
		end
	end
	return nil
end

-- Blinkers become half width with the hazard button next to them. When both blinkers are
-- directly above each other, the hazard button is as high as both of them.
local function layout()
	for i = 1, OUTPUT_BUTTONS do
		local b = buttons[i]
		b.x, b.y = slotPos(i)
		b.w, b.h = WIDTH, HEIGHT
	end
	if hazardButton.hidden then
		return
	end
	local blinkerL, blinkerR
	for i = 1, OUTPUT_BUTTONS do
		local b = buttons[i]
		if not b.hidden then
			if b.funcName == "blinkerL" and not blinkerL then
				blinkerL = i
			elseif b.funcName == "blinkerR" and not blinkerR then
				blinkerR = i
			end
		end
	end
	local half = math.floor((WIDTH - GAP) / 2)
	local first = blinkerL or blinkerR
	local x1, y1, col1, row1 = slotPos(first)
	buttons[first].w = half
	hazardButton.x, hazardButton.y = x1 + half + GAP, y1
	hazardButton.w, hazardButton.h = WIDTH - half - GAP, HEIGHT
	if blinkerL and blinkerR then
		local x2, y2, col2, row2 = slotPos(blinkerR)
		if col2 == col1 and math.abs(row2 - row1) == 1 then
			buttons[blinkerR].w = half
			hazardButton.y = math.min(y1, y2)
			hazardButton.h = HEIGHT + ROW
		end
	end
end

-- True when the Config setting changed and the setting names only update after a restart
local needsRestart = false

-- Mixer line on the Output Channel (see output.lua)
local mixer = { status = nil, tries = 0, nextTry = 0 }

local function setupMixer()
	if not configs.autoMixer then
		mixer.status = nil
		return
	end
	mixer.status = output.setupMixer(options["Output Channel"])
	mixer.tries = mixer.tries + 1
	mixer.nextTry = getTime() + MIXER_RETRY
end

-- Driving and steering inputs for the button functions.
-- drive / steer are -1024..1024, or nil when no channel is selected.
local vehicle = { }

-- timing = { ... } of the selected config, handed to the functions as ctx.timing
local timing = { }

-- Blink on / off time from the config in 10ms ticks, 1-255 (8 bits on the way to the light module)
local function blinkTime(v)
	if type(v) ~= "number" then
		return BLINK_DEFAULT
	end
	return math.max(1, math.min(255, math.floor(v)))
end

local function readVehicle()
	local function read(src)
		if src and src ~= 0 then
			return getValue(src)
		end
	end
	vehicle.drive = read(vehicle.driveSrc)
	vehicle.steer = read(vehicle.steerSrc)
end

-- Context handed to the functions in functions.lua
local function makeContext(b, t)
	local drive, steer = vehicle.drive, vehicle.steer
	if b.invert then
		drive = drive and -drive
		steer = steer and -steer
	end
	return { button = b, buttons = buttons, state = STATES[b.value].name, drive = drive, steer = steer, t = t,
		timing = timing, autoMode = b.autoMode }
end

-- Physical switch behind a switch position (e.g. "sb" for "SB-" or "!SB↑"), used to see
-- when a 3-way switch is in the middle. nil for logical switches, function switches etc.
local function switchParent(sw)
	if not getSwitchName then
		return nil
	end
	local ok, name = pcall(getSwitchName, math.abs(sw))
	local base = ok and type(name) == "string" and string.match(name, "^!?(S%u)")
	if base and getValue(string.lower(base)) then
		return string.lower(base)
	end
	return nil
end

-- Phone display of the MC Brick Bridge (LightPad 1.7): the widget writes its buttons to
-- /WIDGETS/<name>/remote.txt, the Lua function script BBData sends them to the bridge and
-- hands taps from the phone back over shm var REMOTE_SHM (seq * 256 + stream * 16 + button).
local REMOTE_SHM = 16
local remoteMail = nil

local function writeRemote()
	if not shared.name then
		return
	end
	local f = io.open("/WIDGETS/" .. shared.name .. "/remote.txt", "w")
	if not f then
		return
	end
	local info = model.getInfo()
	io.write(f, "model=", info and info.name or "", "\n", "stream=", tostring(configs.stream or 1), "\n")
	for i, b in ipairs(buttons) do
		if not b.hidden then
			io.write(f, tostring(i), "=", b.title or "", "\n")
		end
	end
	io.close(f)
end

local function applyOptions()
	local cfg = getConfig()
	for i, b in ipairs(buttons) do
		local bc
		if i == HAZARD then
			bc = hazardConfig(cfg)
		else
			bc = cfg.buttons[i]
		end
		b.hidden = (bc == nil)
		b.title = bc and bc.title or ""
		b.taster = bc and bc.taster
		b.mode = bc and bc.mode or "auto"
		b.pos = bc and bc.pos or "down"
		b.funcName = bc and bc.func
		b.func = b.funcName and functions[b.funcName]
		b.blink = (b.func and b.func.blink) == true
		b.flash = b.blink and b.func.flash or nil
		b.forceOn = false
		b.displayValue = nil
		-- auto = true, or a mode of the function (blinkers: "steer")
		b.auto = bc ~= nil and bc.auto ~= nil and bc.auto ~= false
		b.autoMode = b.auto and bc.auto or nil
		b.followA = nil
		b.invert = bc and bc.invert == true
		b.autoActive = nil
		b.autoInit = false
		b.prevValue = nil
		-- Dimmed while another output button is on (e.g. brake light with the tail light)
		local dw = bc and i <= OUTPUT_BUTTONS and type(bc.dimWith) == "number" and bc.dimWith
		b.dimWith = (dw and dw >= 1 and dw <= OUTPUT_BUTTONS and dw ~= i) and dw or nil
		b.style = nil

		-- Switch from the widget settings (with position and invert) wins over src in the config
		local sw = options[srcNames[i]]
		b.sw, b.swParent, b.src = nil, nil, nil
		if sw and sw ~= 0 then
			if shared.switchOptions then
				b.sw = sw
				b.swParent = switchParent(sw)
			else
				b.src = sw
			end
		else
			b.src = bc and bc.src
		end

		b.srcActive = nil
		b.srcKind = nil
		b.pressPrev = nil
		b.midSince = nil
		b.pressTime = nil
		b.deadline = nil
	end

	-- A flashB button on the same switch / src as a flashA button follows it (auto of flashB)
	for i = 1, OUTPUT_BUTTONS do
		local b = buttons[i]
		if not b.hidden and b.funcName == "flashB" and not b.auto and (b.sw or b.src) then
			for j = 1, OUTPUT_BUTTONS do
				local a = buttons[j]
				if not b.followA and not a.hidden and a.funcName == "flashA" and a.sw == b.sw and a.src == b.src then
					b.auto = true
					b.autoMode = true
					b.followA = j
				end
			end
		end
	end

	layout()
	timing = cfg.timing or { }

	-- Source from the widget settings wins over src in the config
	local function inputSrc(settingName, entry)
		local src = options[settingName]
		if not src or src == 0 then
			src = entry and entry.src
		end
		return src
	end
	vehicle.driveSrc = inputSrc(shared.driveName, cfg.driving)
	vehicle.steerSrc = inputSrc(shared.steerName, cfg.steering)

	output.init(configs.stream)
	-- Blink timing of the config, the same on the screen and on the light module
	libGUI.BLINK_ON = blinkTime(timing.blinkOn)
	libGUI.BLINK_OFF = blinkTime(timing.blinkOff)
	output.setBlink(libGUI.BLINK_ON, libGUI.BLINK_OFF)
	-- Double flash outputs (light module 1.6+), button 1 = highest bit
	local mask, maskB = 0, 0
	for i = 1, OUTPUT_BUTTONS do
		local b = buttons[i]
		if not b.hidden and b.flash then
			mask = bit32.bor(mask, bit32.rshift(0x80, i - 1))
			if b.flash == "B" then
				maskB = bit32.bor(maskB, bit32.rshift(0x80, i - 1))
			end
		end
	end
	local flashOn = type(timing.flashOn) == "number" and math.max(1, math.min(63, math.floor(timing.flashOn)))
		or FLASH_ON_DEFAULT
	local flashPeriod = type(timing.flashPeriod) == "number" and math.max(4 * flashOn, math.min(254,
		math.floor(timing.flashPeriod))) or math.max(4 * flashOn, FLASH_PERIOD_DEFAULT)
	libGUI.FLASH_ON, libGUI.FLASH_PERIOD = flashOn, flashPeriod
	output.setFlash(flashOn, flashPeriod, mask, maskB)
	mixer.tries = 0
	setupMixer()

	-- The setting names were built from shared.namesConfig when the radio started.
	-- Remember a changed Config for the next start and show a restart notice until then.
	local wanted = configs[options.Config] and options.Config or 1
	if wanted ~= shared.savedConfig then
		shared.saveNamesConfig(wanted)
		shared.savedConfig = wanted
	end
	needsRestart = (wanted ~= shared.namesConfig)
	writeRemote()
end

-- Is the input value in the switch position the button reacts to?
local function inPosition(v, pos)
	if pos == "up" then
		return v < -512
	elseif pos == "mid" then
		return v >= -512 and v <= 512
	else
		return v > 512
	end
end

-- Read the physical input of a button: a switch position from the widget settings,
-- or a source with "pos" from the config. Returns true when active.
local function readInput(b, t)
	local active, mid
	if b.sw then
		active = getSwitchValue(b.sw)
		local pv = b.swParent and getValue(b.swParent)
		mid = pv ~= nil and pv > -512 and pv < 512
	else
		local v = getValue(b.src) or 0
		active = inPosition(v, b.pos)
		mid = v > -512 and v < 512
	end
	-- Active in the middle: only count it after settling, to ignore passing through mid
	if active and mid then
		if not b.midSince then
			b.midSince = t
		end
		return t - b.midSince >= MID_SETTLE
	end
	b.midSince = nil
	return active
end

local function nextState(state)
	return state % #STATES + 1
end

-- A tap on the phone: same as a tap on the screen
local function checkRemote()
	if not getShmVar then
		return
	end
	local m = getShmVar(REMOTE_SHM) or 0
	if remoteMail == nil then
		remoteMail = m          -- ignore a tap from before the start
		return
	end
	if m == remoteMail then
		return
	end
	remoteMail = m
	local s = math.floor((m % 256) / 16)
	local i = m % 16
	local b = buttons[i]
	if s == (configs.stream or 1) and b and not b.hidden then
		b.value = nextState(b.value)
	end
end

-- Auto detection: an input released within HOLD_TIME is a button (each press toggles),
-- an input that stays active longer is a switch (the virtual button follows it)
local function handleAuto(b, active, t)
	if b.srcActive == nil then
		-- Nobody holds a button at power-up, so an active input must be a switch
		if active then
			b.srcKind = "switch"
			b.value = STATE_ON
		end
	elseif active and not b.srcActive then
		b.pressTime = t
		b.pressPrev = b.value
		if b.srcKind == "switch" then
			b.value = STATE_ON
		else
			b.value = nextState(b.value)
		end
	elseif active then
		if b.srcKind ~= "switch" and t - b.pressTime > HOLD_TIME then
			b.srcKind = "switch"
			b.value = STATE_ON
		end
	elseif b.srcActive then
		if b.pressTime and t - b.pressTime <= HOLD_TIME then
			-- Short press: button. Apply the toggle in case it was mistaken for a switch.
			b.srcKind = "button"
			b.value = nextState(b.pressPrev)
		else
			b.value = STATE_OFF
		end
	end
end

-- Handle inputs and outputs of all buttons. Runs in fullscreen, widget and background mode.
local function process()
	local t = getTime()
	readVehicle()
	checkRemote()
	-- Forcing is set again every cycle by the function that forces
	for _, b in ipairs(buttons) do
		b.forceOn = false
	end
	for _, b in ipairs(buttons) do
		if not b.hidden then
			-- Physical switch / button
			if b.sw or b.src then
				local active = readInput(b, t)
				if b.mode == "follow" then
					if active ~= b.srcActive then
						b.value = active and STATE_ON or STATE_OFF
					end
				elseif b.mode == "toggle" then
					if active and b.srcActive == false then
						b.value = nextState(b.value)
					end
				else
					handleAuto(b, active, t)
				end
				b.srcActive = active
			end

			-- Automatic control from functions.lua; only acts when the result changes,
			-- so touch and switches still work. The first cycle only initializes.
			if b.auto and b.func and b.func.auto then
				local want = b.func.auto(makeContext(b, t))
				if b.autoInit and want ~= nil and want ~= b.autoActive then
					b.value = want and STATE_ON or STATE_OFF
				end
				b.autoActive = want
				b.autoInit = true
			end

			-- Momentary buttons (Taster) fall back to OFF after their time
			if b.value == STATE_OFF then
				b.deadline = nil
			elseif b.taster then
				if not b.deadline then
					b.deadline = t + b.taster
				elseif t > b.deadline then
					b.value = STATE_OFF
					b.deadline = nil
				end
			end

			-- Button actions from functions.lua
			if b.func then
				if b.value ~= b.prevValue then
					if b.value == STATE_OFF then
						if b.prevValue and b.func.onOff then
							b.func.onOff(makeContext(b, t))
						end
					elseif (b.prevValue == nil or b.prevValue == STATE_OFF) and b.func.onOn then
						b.func.onOn(makeContext(b, t))
					end
				end
				if b.value ~= STATE_OFF and b.func.whileOn then
					b.func.whileOn(makeContext(b, t))
				end
			end
			b.prevValue = b.value
		end
	end

	-- Output in a second pass, so functions can force other buttons (e.g. hazards).
	-- Only the 8 output buttons go to the light module, not the hazard button.
	-- Sent states: 0 = off, 1 = on, 2 = blinking (blink function and on),
	-- 3 = dimmed (off, but its dimWith button is on)
	for _, b in ipairs(buttons) do
		if not b.hidden then
			b.displayValue = b.forceOn and STATE_ON or b.value
		end
	end
	local states = { }
	for i = 1, OUTPUT_BUTTONS do
		local b = buttons[i]
		local d = b.dimWith and buttons[b.dimWith]
		local dimmed = not b.hidden and b.displayValue == STATE_OFF
			and d ~= nil and not d.hidden and d.displayValue ~= STATE_OFF
		b.style = dimmed and DIM_STYLE or nil
		if dimmed then
			states[i] = 3
		elseif b.hidden or b.displayValue == STATE_OFF then
			states[i] = 0
		elseif b.blink then
			states[i] = 2
		else
			states[i] = b.displayValue - 1
		end
	end
	output.setHazard(not hazardButton.hidden and hazardButton.displayValue ~= nil and hazardButton.displayValue ~= STATE_OFF)
	output.update(states)

	-- The lpout mix script may load after the widget, so keep looking for it for a while
	if mixer.status == "no lpout" and mixer.tries < MIXER_TRIES and t >= mixer.nextTry then
		setupMixer()
	end
end

-- x position of the title in the header; moved right in App Mode so the EdgeTX logo doesn't cover it
local APP_LOGO_MARGIN = 50
local titleX = COL1

-- Draw on the screen before adding gui elements
function gui.fullScreenRefresh()
	-- Draw header
	lcd.drawFilledRectangle(0, 0, LCD_W, HEADER, COLOR_THEME_SECONDARY1)
	lcd.drawText(titleX, HEADER / 2, getConfig().name, VCENTER + DBLSIZE + libGUI.colors.primary2)
	lcd.drawText(COL4, HEADER / 2 - 8, T("Version: ") .. version, VCENTER + SMLSIZE);
	if mixer.status then
		lcd.drawText(COL4, HEADER / 2 + 8, T("Mixer: ") .. string.gsub(T(mixer.status), " in use$", T(" in use")), VCENTER + SMLSIZE);
	end
	if needsRestart then
		lcd.drawText(COL4 - 10, HEADER / 2 - 8, T("Config changed:"), RIGHT + VCENTER + SMLSIZE + COLOR_THEME_WARNING)
		lcd.drawText(COL4 - 10, HEADER / 2 + 8, T("restart radio for settings"), RIGHT + VCENTER + SMLSIZE + COLOR_THEME_WARNING)
	end
end

-- Draw in widget mode
local function drawWidget()
	lcd.drawRectangle(0, 0, zone.w, zone.h, COLOR_THEME_EDIT)
	lcd.drawText(5, 2, getConfig().name)
	if needsRestart then
		lcd.drawText(zone.w - 5, 2, T("Restart radio!"), RIGHT + SMLSIZE + COLOR_THEME_WARNING)
	end
	-- The hazard button has no field here; the hazards show as both blinkers blinking
	for i = 1, OUTPUT_BUTTONS do
		local b = buttons[i]
		if not b.hidden then
			local x = 5 + math.floor((i - 1) / ROWS) * 95
			local y = 22 + ((i - 1) % ROWS) * 15
			local value = b.displayValue or b.value
			if value ~= STATE_OFF and not (b.blink and not libGUI.blinkOn(b)) then
				lcd.drawFilledRectangle(x, y, 90, 14, STATES[value].bg)
			elseif b.style then
				-- dimmed: a thin bar under the title
				lcd.drawFilledRectangle(x, y + 11, 90, 3, b.style.bar)
			end
			lcd.drawText(x + 1, y - 1, b.title, SMLSIZE)
		end
	end
end

-- App Mode (EdgeTX 2.11+): the widget fills the whole screen all the time
local function isAppMode()
	if lvgl and lvgl.isAppMode then
		local ok, appMode = pcall(lvgl.isAppMode)
		return ok and appMode == true
	end
	return false
end

-- Time the widget got the focus / full screen; swipes are ignored for SWIPE_BLOCK after it,
-- so lifting the finger after the long press doesn't count as a swipe
local SWIPE_BLOCK = 50        -- 10ms ticks (50 = 0.5s)
local focused = false
local focusTime = 0

-- This function is called from the refresh(...) function in the main script
function widget.refresh(event, touchState)
	if event == nil then
		focused = false
		process()
		if isAppMode() then
			-- App Mode without focus: always show the full screen buttons. EdgeTX shows its logo
			-- top left, and the close button can't be used before the widget has focus.
			custom.hidden = true
			titleX = COL1 + APP_LOGO_MARGIN
			gui.draw(false)
		else
			drawWidget()
		end
		return
	end

	-- Full screen, or App Mode with focus
	custom.hidden = false
	titleX = COL1
	if not focused then
		focused = true
		focusTime = getTime()
	end
	-- Swipe left / right hands control back to EdgeTX (leaves full screen / the focus)
	if touchState and (touchState.swipeLeft or touchState.swipeRight)
			and getTime() - focusTime >= SWIPE_BLOCK then
		process()
		lcd.exitFullScreen()
		return
	end
	gui.run(event, touchState)
	process()
end

-- This function is called from the background(...) function in the main script
function widget.background()
	process()
end

function widget.update(opt)
	options = opt
	applyOptions()
end

applyOptions()

-- Return to the create(...) function in the main script
return widget
