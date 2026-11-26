---------------------------------------------------------------------------
-- LightPad - button functions                                           --
--                                                                       --
-- Author:  MisterCreators Custom MOCs                                   --
-- Date:    26.11.2026                                                   --
-- Version: 1.6                                                          --
--                                                                       --
-- License GPLv2: http://www.gnu.org/licenses/gpl-2.0.html               --
---------------------------------------------------------------------------

-- This is where you program what a virtual button does.
-- A button uses a function with func = "<name>" in configs.lua. Every function may define:
--   auto(ctx)    automatic control, only used when the button has auto = true.
--                Return true = turn ON, false = turn OFF, nil = leave as it is.
--                The button only follows changes of the result, so touch and switches still work.
--   onOn(ctx)    runs once when the button turns on
--   onOff(ctx)   runs once when the button turns off
--   whileOn(ctx) runs every cycle while the button is on
--   blink        true = the button blinks on screen while it is on, and the light module
--                gets the state "blinking" (2) and blinks the output by itself
--   flash        "A" or "B" (together with blink = true): the light module gives a double flash
--                instead of blinking (firmware 1.6+), phase B always alternates with phase A
--   autoDefault  false = the LightPad Editor doesn't switch "Automatic" on when the function is chosen
--   needs        inputs the function uses: { "drive" } and / or { "steer" }. The widget settings
--                "Driving Src" / "Steering Src" only appear when a button of the config needs them.
--
-- ctx contains:
--   ctx.button   the virtual button (title, value = state index); you may store your own values in it
--   ctx.buttons  all virtual buttons; set other.forceOn = true in whileOn to force another button ON
--                for this cycle without changing its own state (other.funcName is its func)
--   ctx.state    the state of the button, e.g. "OFF" or "ON"
--   ctx.autoMode the value of auto in the config: true, or a mode name like "steer"
--   ctx.drive    driving channel  -1024..1024 (nil when no channel is selected), positive = forward
--   ctx.steer    steering channel -1024..1024 (nil when no channel is selected), positive = right
--   ctx.t        time in 10ms ticks
--   ctx.timing   timing = { ... } of the config (empty table when the config has none)
-- drive and steer are already flipped when the button has invert = true.

-- Settings for the automatic functions
local THRESHOLD  = 50    -- dead band around neutral (0-1024)
local BRAKE_TIME = 100   -- default 10ms ticks the brake light stays on (100 = 1s), timing.brake in the config
local STEER_ON   = 30    -- blinker mode "steer": default steering in % that turns the blinker on, timing.steerOn
local STEER_HOLD = 50    -- blinker mode "steer": default 10ms ticks it stays on after steering back, timing.steerHold

-- Direction of a channel value: 1, -1 or 0 inside the dead band
local function direction(v)
	if v > THRESHOLD then
		return 1
	elseif v < -THRESHOLD then
		return -1
	end
	return 0
end

-- Blinker auto cancel: once the model has steered in the blinker's direction
-- and the steering comes back to center, the blinker turns off.
local function blinkerAuto(ctx, side)
	local b = ctx.button
	if not ctx.steer or ctx.state == "OFF" then
		b.turned = false
		return nil
	end
	local dir = direction(ctx.steer)
	if dir == side then
		b.turned = true
	elseif dir == 0 and b.turned then
		b.turned = false
		return false
	end
	return nil
end

-- Blinker mode "steer" (auto = "steer"): the blinker turns on as soon as the model steers
-- further than timing.steerOn (%) in its direction, and off again timing.steerHold after the
-- steering came back below half of that. It only acts on changes, so touch / switches still work.
local function blinkerSteer(ctx, side)
	local b = ctx.button
	if not ctx.steer then
		return nil
	end
	local on = (ctx.timing.steerOn or STEER_ON) * 1024 / 100
	local v = ctx.steer * side
	if v > on then
		b.steerOn = true
		b.steerOffAt = nil
	elseif b.steerOn then
		if v < on / 2 then
			b.steerOffAt = b.steerOffAt or (ctx.t + (ctx.timing.steerHold or STEER_HOLD))
			if ctx.t >= b.steerOffAt then
				b.steerOn = false
				b.steerOffAt = nil
			end
		else
			b.steerOffAt = nil
		end
	end
	return b.steerOn == true
end

local function blinker(ctx, side)
	if ctx.autoMode == "steer" then
		return blinkerSteer(ctx, side)
	end
	return blinkerAuto(ctx, side)
end

local functions = { }

-- Reverse light: ON while the throttle is pushed backwards
functions.reverse = {
	needs = { "drive" },
	auto = function(ctx)
		if not ctx.drive then
			return nil
		end
		return direction(ctx.drive) == -1
	end,
}

-- Brake light: ON for timing.brake (default BRAKE_TIME) when the throttle goes from forward
-- back to neutral or into reverse, and when it comes back from reverse to neutral
functions.brake = {
	needs = { "drive" },
	auto = function(ctx)
		local b = ctx.button
		if not ctx.drive then
			return nil
		end
		local dir = direction(ctx.drive)
		if b.lastDir and b.lastDir ~= 0 and dir ~= b.lastDir and not (b.lastDir == -1 and dir == 1) then
			b.brakeUntil = ctx.t + (ctx.timing.brake or BRAKE_TIME)
		elseif dir ~= 0 and b.lastDir == 0 then
			-- Throttle applied again from neutral
			b.brakeUntil = nil
		end
		b.lastDir = dir
		return b.brakeUntil ~= nil and ctx.t <= b.brakeUntil
	end,
}

-- Blinkers: auto = true turns them off after a turn in their direction,
-- auto = "steer" turns them on while steering in their direction (see blinkerSteer)
functions.blinkerL = {
	blink = true,
	needs = { "steer" },
	auto = function(ctx) return blinker(ctx, -1) end,
}

functions.blinkerR = {
	blink = true,
	needs = { "steer" },
	auto = function(ctx) return blinker(ctx, 1) end,
}

-- Double flash (emergency vehicle flashers), phase A and B always flash in turn.
-- Each one is a normal button, so A and B can be switched together or separately.
-- flashB with auto = true follows the flashA buttons. When a flashB button uses the same switch
-- as a flashA button, the widget links them by itself (button.followA) and it follows only that one.
functions.flashA = {
	blink = true,
	flash = "A",
}

functions.flashB = {
	blink = true,
	flash = "B",
	autoDefault = false,
	auto = function(ctx)
		local found, on = false, false
		local link = ctx.button.followA
		for i, other in ipairs(ctx.buttons) do
			if other.funcName == "flashA" and not other.hidden and (link == nil or link == i) then
				found = true
				on = on or other.value ~= 1
			end
		end
		if not found then
			return nil
		end
		return on
	end,
}

-- Hazards: both blinkers on. Their own state is kept and comes back when the hazards turn off.
functions.hazards = {
	blink = true,
	whileOn = function(ctx)
		for _, other in ipairs(ctx.buttons) do
			if other.funcName == "blinkerL" or other.funcName == "blinkerR" then
				other.forceOn = true
			end
		end
	end,
}

-- Example for your own function:
-- functions.horn = {
-- 	onOn = function(ctx) playTone(400, 300, 0) end,
-- 	whileOn = function(ctx) end,
-- 	onOff = function(ctx) end,
-- }

return functions
