---------------------------------------------------------------------------
-- LightPad                                                               --
--                                                                       --
-- Author:  MisterCreators Custom MOCs                                   --
-- Original Author:  Jesper Frickmann                                    --
-- Date:    07.10.2026                                                   --
-- Version: 1.3                                                          --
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

-- Widget name, must be the same as the folder name. Change it when you copy the
-- widget (e.g. "LightPad2" in /WIDGETS/LightPad2/) and give the copy its own stream in configs.lua.
local name = "LightPad2"
local libGUI

-- Return GUI library table (local, so copies of the widget don't overwrite each other)
local function loadGUI()
	if not libGUI then
	-- Loadable code chunk is called immediately and returns libGUI
		libGUI = loadScript("/WIDGETS/" .. name .. "/libgui.lua")
	end
  
	return libGUI()
end

---------------------------------------------------------------------------
-- The following widget implementation demonstrates how to use the       --
-- library and how to create a dynamically loadable widget to minimize   --
-- the amount of memory consumed when the widget is not being used.      --
-- You do not need to run the widget to use the library.                 --
---------------------------------------------------------------------------

-- Button configurations and widget settings
local configs = loadScript("/WIDGETS/" .. name .. "/configs.lua")()

-- The widget settings are built only once, when the widget script loads. Their names follow
-- the config stored in this file; the widget writes it when the Config setting changes,
-- and the new names appear after restarting the radio.
local NAMES_FILE = "/WIDGETS/" .. name .. "/names.cfg"

local function readNamesConfig()
	local f = io.open(NAMES_FILE, "r")
	if not f then
		return 1
	end
	local n = tonumber(io.read(f, 8))
	io.close(f)
	if n and configs[n] then
		return n
	end
	return 1
end

local function saveNamesConfig(n)
	local f = io.open(NAMES_FILE, "w")
	if f then
		io.write(f, tostring(n))
		io.close(f)
	end
end

-- Everything loadable.lua needs from this widget copy
local shared = {
	name      = name,
	loadGUI   = loadGUI,
	configs   = configs,
	-- Button functions (what a button does)
	functions = loadScript("/WIDGETS/" .. name .. "/functions.lua")(),
	-- Output to the lpout mix script
	output    = loadScript("/WIDGETS/" .. name .. "/output.lua")(),
	-- Names of the source options per button, filled below
	srcNames  = { },
	-- Config the setting names were built from, and how to change it for the next start
	namesConfig     = readNamesConfig(),
	saveNamesConfig = saveNamesConfig,
}
shared.savedConfig = shared.namesConfig
local srcNames = shared.srcNames

local function create(zone, options)
	-- Loadable code chunk is called immediately and returns a widget table
	return loadScript("/WIDGETS/" .. name .. "/loadable.lua")(zone, options, shared)
end

local function refresh(widget, event, touchState)
	widget.refresh(event, touchState)
end

local function background(widget)
	widget.background()
end

-- EdgeTX allows 5 widget options before 2.11, 10 from 2.11 on, 13 tested on 2.12.1
local MAX_OPTIONS = 5
local _, _, major, minor = getVersion()
if major > 2 or (major == 2 and minor >= 12) then
	MAX_OPTIONS = 13
elseif major == 2 and minor >= 11 then
	MAX_OPTIONS = 10
end

-- What does the config the names are built from need?
local namesCfg = configs[shared.namesConfig]
local needs = { }
for i = 1, 8 do
	local bc = namesCfg.buttons[i]
	if bc and bc.func then
		if bc.func == "blinkerL" or bc.func == "blinkerR" then
			needs.hazards = true
		end
		local f = shared.functions[bc.func]
		for _, input in ipairs(f and f.needs or { }) do
			needs[input] = true
		end
	end
end

-- Button and hazard inputs use the switch picker (switch position and invert, e.g. "!SB↑"),
-- on firmware without it the source picker
shared.switchOptions = (SWITCH ~= nil)
local INPUT_TYPE = SWITCH or SOURCE

-- Name of a setting from the title in the config: "<title> Src"
local function settingName(entry, default)
	return ((entry and entry.title) or default) .. " Src"
end
local hazardName = settingName(namesCfg.hazards, "Hazards")
shared.driveName = settingName(namesCfg.driving, "Driving")
shared.steerName = settingName(namesCfg.steering, "Steering")

-- Settings below the button sources, only those the config needs
local extras = { }
if needs.hazards then
	extras[#extras + 1] = { hazardName, INPUT_TYPE, 0 }
end
-- Inputs the model uses for driving and steering, for the automatic light functions
if needs.drive then
	extras[#extras + 1] = { shared.driveName, SOURCE, 0 }
end
if needs.steer then
	extras[#extras + 1] = { shared.steerName, SOURCE, 0 }
end
-- Channel (CH1-CH32) the serial stream for the light module goes to, 0 = off
extras[#extras + 1] = { "Output Channel", VALUE, 0, 0, 32 }

local options = {
	{ "Config", VALUE, 1, 1, 10 },
}

-- Switch / button for each virtual button, named after its title ("<title> Src").
-- Buttons that don't fit can get their input from "src" in configs.lua.
local srcSlots = MAX_OPTIONS - #options - #extras
local used = { [hazardName] = needs.hazards, [shared.driveName] = needs.drive, [shared.steerName] = needs.steer }
for i = 1, 8 do
	local bc = namesCfg.buttons[i]
	local srcName = bc and (bc.title .. " Src")
	if not srcName or used[srcName] then
		srcName = "Btn" .. i .. "Src"
	end
	used[srcName] = true
	srcNames[i] = srcName
	if bc and srcSlots > 0 then
		options[#options + 1] = { srcName, INPUT_TYPE, 0 }
		srcSlots = srcSlots - 1
	end
end
-- Source of the hazard button (button 9)
srcNames[9] = hazardName

for _, extra in ipairs(extras) do
	options[#options + 1] = extra
end

local function update(widget, options)
	widget.update(options)
end

return {
	name = name,
	create = create,
	refresh = refresh,
	background = background,
	options = options,
	update = update
}