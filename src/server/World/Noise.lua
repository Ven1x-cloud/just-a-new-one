--[[
	Noise.lua  —  Deterministische ruis (geen Roblox-random, geen os.time)

	Alles hangt aan de ServerSeed. Dezelfde seed + dezelfde chunkcoördinaten
	geven altijd exact dezelfde berg, hetzelfde bos en dezelfde kust — ook als
	de chunk uren later opnieuw geladen wordt. Dat is de basis van
	"visited chunks worden nooit overschreven".

	Value-noise + fbm (4 octaven) in plain Lua, dus ook testbaar buiten Roblox.
]]

local Noise = {}

local MOD = 2147483647

local function hash2(ix, iy, seed)
	-- Coördinaten eerst verkleinen: voorkomt precisieverlies bij 10^13 studs
	local x = ix % 100003
	local y = iy % 100019
	local s = seed % 999983
	local h = (x * 73856093 + y * 19349663 + s * 83492791) % MOD
	if h < 0 then
		h = h + MOD
	end
	return h / MOD
end

Noise.hash2 = hash2

local function smooth(t)
	return t * t * (3 - 2 * t)
end

--- Value noise in [-1, 1] op punt (x, y).
function Noise.value2(x, y, seed)
	local x0 = math.floor(x)
	local y0 = math.floor(y)
	local fx = smooth(x - x0)
	local fy = smooth(y - y0)

	local v00 = hash2(x0, y0, seed) * 2 - 1
	local v10 = hash2(x0 + 1, y0, seed) * 2 - 1
	local v01 = hash2(x0, y0 + 1, seed) * 2 - 1
	local v11 = hash2(x0 + 1, y0 + 1, seed) * 2 - 1

	local a = v00 + (v10 - v00) * fx
	local b = v01 + (v11 - v01) * fx
	return a + (b - a) * fy
end

--- Fractal brownian motion: bergen met detail.
function Noise.fbm2(x, y, seed, octaves, lacunarity, gain)
	octaves = octaves or 4
	lacunarity = lacunarity or 2
	gain = gain or 0.5
	local amp = 1
	local freq = 1
	local sum = 0
	local norm = 0
	for i = 1, octaves do
		sum = sum + Noise.value2(x * freq, y * freq, seed + i * 131) * amp
		norm = norm + amp
		amp = amp * gain
		freq = freq * lacunarity
	end
	return sum / math.max(norm, 0.0001)
end

--- 0..1 variant, handig voor biome-keuzes.
function Noise.unit2(x, y, seed)
	return (Noise.fbm2(x, y, seed) + 1) * 0.5
end

--- Pseudo-random keuze uit een lijst, deterministisch per cel.
function Noise.pick(list, ix, iy, seed)
	local n = #list
	if n == 0 then
		return nil
	end
	local r = hash2(ix, iy, seed)
	local index = math.floor(r * n) + 1
	if index > n then
		index = n
	end
	return list[index], r
end

return Noise
