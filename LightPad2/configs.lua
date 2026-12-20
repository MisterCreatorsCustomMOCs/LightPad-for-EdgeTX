---------------------------------------------------------------------------
-- LightPad - button configurations                                       --
--                                                                       --
-- Author:  MisterCreators Custom MOCs                                   --
-- Date:    07.10.2026                                                   --
-- Version: 1.3                                                          --
--                                                                       --
-- License GPLv2: http://www.gnu.org/licenses/gpl-2.0.html               --
---------------------------------------------------------------------------

-- Widget settings (one widget copy = one light module):
--   stream    = stream number 1-6, must be different for every widget copy.
--               Stream n is the output "LPn" of the mix script lpout.lua.
--   autoMixer = true:  the widget adds the mixer line "LPn" on the Output Channel if the channel is empty
--               false: set up the mixer line yourself
--
-- Button configurations, selected with the "Config" widget setting (max. 8 buttons each).
-- The switch settings in the widget menu are named "<title> Src" after the buttons of the selected
-- config. There you pick the switch together with its position (e.g. "SB↑", "SB-", "SB↓") or
-- inverted ("!SB↑"), so two virtual buttons can share one 3-way switch.
-- EdgeTX builds the settings only at startup, so after changing Config restart the radio.
-- The driving, steering and hazards source settings only appear when the config needs them.
-- Per button:
--   title  = label shown on the button
--   taster = optional momentary time in 10ms ticks (100 = 1s), button falls back to OFF afterwards
--   src    = optional input (e.g. "sh") used when no switch is selected in the widget settings
--   pos    = only together with src: position that counts as active, "up", "mid" or "down" (default "down")
--   mode   = optional input mode: "auto" (default) = detect button or switch automatically
--                                 "toggle"         = every activation goes to the next state (button)
--                                 "follow"         = ON while the input is active, otherwise OFF (switch)
--   func   = optional function from functions.lua: "reverse", "brake", "blinkerL", "blinkerR",
--            "flashA", "flashB" (double flash, A and B always flash in turn, light module 1.6+)
--            or one you programmed yourself
--   auto   = true to let the function switch the button automatically (default false),
--            needs the driving / steering source widget settings
--            blinkers: true = off after a turn, "steer" = on while steering in their direction
--            flashB:   true = follows the flashA buttons (automatic when both use the same switch)
--   invert = true flips the direction of the driving and steering channel for this button,
--            use it when the light reacts to the wrong direction (default false)
--   dimWith = optional number of another button (1-8): while that button is on and this one is off,
--            the output is dimmed (e.g. brake light dimmed with the tail light, full when braking).
--            Needs light module firmware 1.3 or newer, older modules keep the output off.
--
-- Timing of the automatic functions, optional per config:
--   timing = { brake = 100, blinkOn = 50, blinkOff = 50 }   all in 10ms ticks
--     brake    = time the brake light stays on (default 100 = 1s)
--     blinkOn  = blinkers / hazards on time  (default 50 = 0.5s, max. 255)
--     blinkOff = blinkers / hazards off time (default 50 = 0.5s, max. 255)
--     The blink timing is the same on the screen and on the light module (firmware 1.4+).
--     steerOn     = blinker mode "steer": steering in % that turns the blinker on (default 30)
--     steerHold   = blinker mode "steer": time it stays on after steering back (default 50 = 0.5s)
--     flashOn     = double flash: time of one flash (default 5 = 50ms, max. 63)
--     flashPeriod = double flash: time from one double flash to the next (default 80 = 0.8s, max. 254)
--
-- Hazards: as soon as a config has a "blinkerL" or "blinkerR" button, an extra hazard button
-- appears next to the blinkers. It is not one of the 8 outputs, it only switches the blinkers.
-- Optional per config: hazards = { title = "...", src = "...", mode = "...", pos = "..." }
-- (same meaning as for the buttons; the "<title> Src" widget setting wins over src)
--
-- Driving and steering inputs for the automatic functions, optional per config:
--   driving  = { title = "...", src = "..." }   setting "<title> Src", default "Driving Src"
--   steering = { title = "...", src = "..." }   setting "<title> Src", default "Steering Src"
-- (src is used when no source is selected in the widget settings)
return {
	stream    = 2,
	autoMixer = true,

	-- Config 1
	{
		name = "LightPad",
		hazards  = { title = "Warnblinker" },
		driving  = { title = "Gas" },
		steering = { title = "Lenkung" },
		buttons = {
			{ title = "Blinker L", func = "blinkerL", auto = true, invert = false },
			{ title = "Blinker R", func = "blinkerR", auto = true, invert = false },
			{ title = "Ausgang 3" },
			{ title = "Licht" },
			{ title = "Arbeitslicht" },
			{ title = "Rundumleuchte" },
			{ title = "Bremslicht", func = "brake", auto = true, invert = false },
			{ title = "Rücklicht" , func = "reverse", auto = true, invert = false },
		},
	},

	-- Config 2
	{
		name = "LightPad",
		hazards  = { title = "Hazards" },
		driving  = { title = "Throttle" },
		steering = { title = "Steering" },
		buttons = {
			{ title = "Blinker L", func = "blinkerL", auto = true, invert = false },
			{ title = "Blinker R", func = "blinkerR", auto = true, invert = false },
			{ title = "Output 3" },
			{ title = "Light" },
			{ title = "Worklight" },
			{ title = "Worklight2" },
			{ title = "Brakelight", func = "brake", auto = true, invert = false },
			{ title = "Reverselight" , func = "reverse", auto = true, invert = false },
		},
	},
	
	-- Config 3
	{
		name = "LightPad",

		buttons = {
			{ title = "Light 1" },
			{ title = "Light 2" },
			{ title = "Light 3" },
			{ title = "Light 4" },
			{ title = "Light 5" },
			{ title = "Light 6" },
			{ title = "Light 7" },
			{ title = "Light 8" },
		},
	},
}
