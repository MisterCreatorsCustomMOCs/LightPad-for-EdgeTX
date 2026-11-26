---------------------------------------------------------------------------
-- LightPad - serial output mix script                                   --
--                                                                       --
-- Author:  MisterCreators Custom MOCs                                   --
-- Date:    26.11.2026                                                   --
-- Version: 1.6                                                          --
--                                                                       --
-- License GPLv2: http://www.gnu.org/licenses/gpl-2.0.html               --
---------------------------------------------------------------------------

-- Turns the button states of up to 6 LightPad widgets into serial streams.
-- Install: Model settings -> Custom scripts -> lpout. Each widget copy has its own
-- stream number (configs.lua), stream n is output "LPn" and goes to the widget's Output Channel.
--
-- Input from the widgets (shared memory, see output.lua of the widget):
--   stream n uses shm vars 2n-1 (buttons 1-4) and 2n (buttons 5-8),
--   bits 0-7: 2 bits per button state, button 1 / 5 in the highest bits.
--   shm var 2n-1 also holds the blink timing in 10ms ticks: bits 16-23 on time, bits 8-15 off time
--   (0 = no timing from the widget, then no settings frames are sent).
--   Double flash (LightPad 1.6): shm var 2n-1 bits 24-29 = flash time in 10ms ticks,
--   shm var 2n bits 24-30 = flash period in 20ms ticks, bits 8-15 = flash outputs,
--   bits 16-23 = flash outputs in phase B (output 1 / button 1 = highest bit).
--   No flash outputs = no flash settings frames.
--
-- Protocol on the channel (for the light module):
--   Every symbol is a channel level held for SYMBOL_TIME.
--   SYNC     = lowest level (-1024 = ~988us), starts a state frame
--   MARK     = level between SYNC and symbol 0 (-876 = ~1062us), starts a settings frame
--   symbol   = one of 16 levels, LEVEL_MIN + value * LEVEL_STEP (~1100us to ~2000us, ~59us apart)
--              bit 3     = toggle bit, alternates 0,1,0,1... within the frame, so two
--                          symbols in a row never have the same level (decode on level change)
--              bits 0-2  = 3 data bits
--   frame    = SYNC or MARK, 6 data symbols (18 bits, 3 per symbol), 1 checksum symbol
--              state frame:    the 16 state bits (button 1 first, 2 bits each) + 2 zero bits
--                    state: 0 = off, 1 = on, 2 = blinking (the light module blinks),
--                           3 = dimmed (light module 1.3+, older modules: off)
--              settings frame: 2 bit type + 16 bits (light module 1.4+, older modules ignore it)
--                    type 0 = blink timing: 8 bit on time + 8 bit off time in 10ms units
--                    type 1 = flash timing: 8 bit flash time + 8 bit period in 10ms units (module 1.6+)
--                    type 2 = flash outputs: 8 bit mask flash outputs + 8 bit mask phase B (module 1.6+)
--              checksum: XOR of the 6 data values (3 bits)
--   Frames are sent back to back, a settings frame after every SETTINGS_EVERY state frames
--   (the settings types take turns) and right after a setting changed. A state change restarts the frame right away (new SYNC),
--   the light module drops the unfinished frame. At most MAX_RESTARTS restarts in a row,
--   so a fast changing state can not stop the frames.

local STREAMS          = 6
local SLOTS_PER_STREAM = 2
local SYMBOL_TIME      = 3      -- 10ms ticks each symbol is held (3 = 30ms, was 5 = 50ms)
local MAX_RESTARTS     = 2      -- frame restarts in a row before a frame is sent completely
local SETTINGS_EVERY   = 4      -- state frames between two settings frames
local LEVEL_SYNC       = -1024
local LEVEL_MARK       = -876   -- start of a settings frame
local LEVEL_MIN        = -800   -- level of symbol value 0
local LEVEL_STEP       = 120    -- level difference between two symbol values
local SETTINGS_BLINK   = 0      -- settings frame type: blink timing
local SETTINGS_FLASH   = 1      -- settings frame type: flash timing
local SETTINGS_FLASHOUT = 2     -- settings frame type: flash outputs and phases

local outputs = { "LP1", "LP2", "LP3", "LP4", "LP5", "LP6" }

local streams = { }
for s = 1, STREAMS do
	streams[s] = { frame = { }, pos = 1, nextTime = 0, level = LEVEL_SYNC, bits = nil, restarts = 0,
		count = 0, settings = nil, sent = { }, turn = 0 }
end

-- Read the 16 state bits of a stream from shared memory
local function readStates(stream)
	local bits = 0
	local base = (stream - 1) * SLOTS_PER_STREAM
	for slot = 1, SLOTS_PER_STREAM do
		bits = bit32.bor(bit32.lshift(bits, 8), bit32.band(getShmVar(base + slot) or 0, 0xFF))
	end
	return bits
end

-- Blink on / off time of a stream (16 bits, on time in the high byte), nil when the widget sends none
local function readBlink(stream)
	local v = bit32.band(bit32.rshift(getShmVar((stream - 1) * SLOTS_PER_STREAM + 1) or 0, 8), 0xFFFF)
	if bit32.band(v, 0xFF) == 0 or bit32.rshift(v, 8) == 0 then
		return nil
	end
	return v
end

-- Double flash of a stream: timing (16 bits, flash time in the high byte, period in the low byte,
-- both in 10ms) and outputs (16 bits, mask in the high byte, phase B in the low byte), or nil
local function readFlash(stream)
	local v1 = getShmVar((stream - 1) * SLOTS_PER_STREAM + 1) or 0
	local v2 = getShmVar((stream - 1) * SLOTS_PER_STREAM + 2) or 0
	local mask  = bit32.band(bit32.rshift(v2, 8), 0xFF)
	local maskB = bit32.band(bit32.rshift(v2, 16), 0xFF)
	local on     = bit32.band(bit32.rshift(v1, 24), 0x3F)
	local period = math.min(255, bit32.band(bit32.rshift(v2, 24), 0x7F) * 2)
	if mask == 0 or on == 0 or period == 0 then
		return nil
	end
	return bit32.bor(bit32.lshift(on, 8), period), bit32.bor(bit32.lshift(mask, 8), bit32.band(maskB, mask))
end

-- Settings of a stream as a list of { type, 16 bit value }
local function readSettings(stream)
	local list = { }
	local blink = readBlink(stream)
	if blink then
		list[#list + 1] = { SETTINGS_BLINK, blink }
	end
	local ftime, fout = readFlash(stream)
	if ftime then
		list[#list + 1] = { SETTINGS_FLASH, ftime }
		list[#list + 1] = { SETTINGS_FLASHOUT, fout }
	end
	return list
end

-- 18 data bits -> list of channel levels, starting with the given SYNC / MARK level
local function encode(start, bits)
	local frame = { start }
	local checksum = 0
	for i = 5, 0, -1 do
		local data = bit32.band(bit32.rshift(bits, i * 3), 7)
		checksum = bit32.bxor(checksum, data)
		frame[#frame + 1] = data
	end
	frame[#frame + 1] = checksum
	-- Add the toggle bit and convert to levels
	for i = 2, #frame do
		local toggle = (i % 2) * 8
		frame[i] = LEVEL_MIN + (frame[i] + toggle) * LEVEL_STEP
	end
	return frame
end

-- State frame: 16 state bits + 2 zero bits, also returns the state bits it carries
local function buildFrame(stream)
	local states = readStates(stream)
	return encode(LEVEL_SYNC, bit32.lshift(states, 2)), states
end

-- Settings frame: 2 bit type + 16 bits
local function buildSettings(kind, v)
	return encode(LEVEL_MARK, bit32.bor(bit32.lshift(kind, 16), v))
end

-- Settings frame to send now, or nil: first a setting that changed, otherwise the next one in turn
-- when SETTINGS_EVERY state frames have been sent
local function nextSettings(st, stream)
	local list = readSettings(stream)
	if #list == 0 or st.settings then
		return nil
	end
	for _, s in ipairs(list) do
		if st.sent[s[1]] ~= s[2] then
			return s
		end
	end
	if st.count >= SETTINGS_EVERY then
		st.turn = st.turn % #list + 1
		return list[st.turn]
	end
	return nil
end

local function step(stream, t)
	local st = streams[stream]
	if t >= st.nextTime then
		if st.pos > #st.frame then
			-- previous frame complete: a settings frame when it is due or a setting changed
			local s = nextSettings(st, stream)
			if s then
				st.frame = buildSettings(s[1], s[2])
				st.settings = s[1]
				st.sent[s[1]] = s[2]
				st.count = 0
			else
				st.frame, st.bits = buildFrame(stream)
				st.settings = nil
				st.count = st.count + 1
			end
			st.pos = 1
			st.restarts = 0
		elseif st.restarts < MAX_RESTARTS and readStates(stream) ~= st.bits then
			-- state changed: drop the running frame and send the new states right away
			if st.settings then
				st.sent[st.settings] = nil -- the dropped settings frame is sent again
			end
			st.frame, st.bits = buildFrame(stream)
			st.settings = nil
			st.pos = 1
			st.restarts = st.restarts + 1
		end
		st.level = st.frame[st.pos]
		st.pos = st.pos + 1
		st.nextTime = t + SYMBOL_TIME
	end
	return st.level
end

local function run()
	local t = getTime()
	return step(1, t), step(2, t), step(3, t), step(4, t), step(5, t), step(6, t)
end

return { output = outputs, run = run }
