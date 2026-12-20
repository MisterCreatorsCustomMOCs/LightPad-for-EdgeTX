---------------------------------------------------------------------------
-- LightPad - output to the lpout mix script                             --
--                                                                       --
-- Author:  MisterCreators Custom MOCs                                   --
-- Date:    14.12.2026                                                   --
-- Version: 1.7                                                          --
--                                                                       --
-- License GPLv2: http://www.gnu.org/licenses/gpl-2.0.html               --
---------------------------------------------------------------------------

-- The widget hands its button states to the mix script /SCRIPTS/MIXES/lpout.lua over shared
-- memory; the mix script builds and times the serial stream (protocol: see lpout.lua).
-- Stream n uses shm vars 2n-1 (buttons 1-4) and 2n (buttons 5-8), 2 bits per button in bits 0-7.
-- Shm var 2n-1 also carries the blink timing in 10ms ticks: bits 16-23 on time, bits 8-15 off time.
-- Double flash (lpout 1.6): shm var 2n-1 bits 24-29 = flash time in 10ms ticks, shm var 2n
-- bits 24-30 = flash period in 20ms ticks, bits 8-15 = flash outputs, bits 16-23 = phase B outputs.
-- Hazards (1.7, for the phone display): shm var 2n-1 bit 30 = hazard button on (lpout ignores it).

local M = { }

local SLOTS_PER_STREAM = 2
local BUTTONS_PER_SLOT = 4
local BITS_PER_STATE   = 2
local MIX_NAME         = "LPad"

local stream = 1
local lastSlots = { }
local blinkBits = 0
local flashBits = { 0, 0 }
local hazardBit = 0

function M.init(s)
	stream = s or 1
	lastSlots = { }
end

-- Blink on / off time in 10ms ticks (1-255), sent to the light module with the states
function M.setBlink(on, off)
	blinkBits = bit32.bor(bit32.lshift(on, 16), bit32.lshift(off, 8))
	lastSlots = { }
end

-- Double flash: flash time in 10ms ticks (1-63), period in 10ms ticks (sent in 20ms steps, max. 254),
-- mask = flash outputs, maskB = flash outputs in phase B (8 bits each, button 1 = highest bit)
function M.setFlash(on, period, mask, maskB)
	if mask == 0 then
		flashBits = { 0, 0 }
	else
		on = math.max(1, math.min(63, on))
		period = math.max(1, math.min(127, math.floor((period + 1) / 2)))
		flashBits = {
			bit32.lshift(on, 24),
			bit32.bor(bit32.lshift(period, 24), bit32.lshift(bit32.band(maskB, mask), 16), bit32.lshift(mask, 8)),
		}
	end
	lastSlots = { }
end

-- Hazard button on / off (only shown on the phone display of the MC Brick Bridge)
function M.setHazard(on)
	hazardBit = on and 0x40000000 or 0
end

-- Write the button states (0-based, 0 = OFF) to shared memory, only on change
function M.update(states)
	if not setShmVar then
		return
	end
	for slot = 1, SLOTS_PER_STREAM do
		local bits = 0
		for j = 1, BUTTONS_PER_SLOT do
			local s = states[(slot - 1) * BUTTONS_PER_SLOT + j] or 0
			bits = bit32.bor(bit32.lshift(bits, BITS_PER_STATE), bit32.band(s, 2 ^ BITS_PER_STATE - 1))
		end
		if slot == 1 then
			bits = bit32.bor(bits, blinkBits, hazardBit)
		end
		bits = bit32.bor(bits, flashBits[slot])
		if bits ~= lastSlots[slot] then
			setShmVar((stream - 1) * SLOTS_PER_STREAM + slot, bits)
			lastSlots[slot] = bits
		end
	end
end

-- Find the source index of the mix script output "LP<stream>"
local function findSource()
	local target = "LP" .. stream
	if getSourceIndex then
		local ok, idx = pcall(getSourceIndex, target)
		if ok and idx then
			return idx
		end
	end
	if getSourceName then
		for i = 1, 1024 do
			local ok, n = pcall(getSourceName, i)
			if ok and type(n) == "string" and string.sub(n, -#target) == target then
				return i
			end
		end
	end
	return nil
end

-- Make sure the Output Channel has a mixer line with the lpout output as source.
-- Only adds a line to an empty channel, so an existing mixer setup is never changed.
-- Returns a status: "off", "ok", "added", "no lpout" or "CHn in use"
function M.setupMixer(channel)
	if not channel or channel == 0 then
		return "off"
	end
	local src = findSource()
	if not src then
		return "no lpout"
	end
	local ch = channel - 1
	local count = model.getMixesCount(ch)
	for i = 0, count - 1 do
		local mix = model.getMix(ch, i)
		if mix and mix.source == src then
			return "ok"
		end
	end
	if count > 0 then
		return "CH" .. channel .. " in use"
	end
	model.insertMix(ch, 0, { name = MIX_NAME, source = src, weight = 100, offset = 0 })
	return "added"
end

return M
