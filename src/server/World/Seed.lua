--[[
	Seed.lua  —  ServerSeed & Virtual Sector Coordinates

	Twee problemen die dit oplost:
	  1. Elke server moet een ANDERE wereld hebben  -> ServerSeed (willekeurig,
	     één keer per server, nooit opgeslagen in de client).
	  2. Roblox Vector3 is 32-bit float: op 10^16 studs gaat alles trillen.
	     -> Virtual Sector Coordinates: we bewaren alleen "welke sector" +
	     "waar lokaal in die sector", en zetten spelers fysiek rond (0,0,0).

	Sector = 1.000.000 studs. Binnen een sector blijft alles millimeternauwkeurig.
]]

local Seed = {}

Seed.SECTOR_SIZE = 1000000 -- studs per sector (ver onder de float-grens)
Seed.CHUNK_SIZE = 512 -- studs per chunk

local current = nil

--- Maakt (of pakt) de seed van deze server.
function Seed.get()
	if current == nil then
		local MIN = 1
		local MAX = 9007199254740
		-- math.random is seeded per server door Roblox zelf
		current = math.random() * (MAX - MIN) + MIN
		current = math.floor(current)
	end
	return current
end

--- Alleen voor tests / admin-commands.
function Seed.set(seed)
	current = math.floor(seed)
end

--- Afgeleide seed per systeem, zodat terrein en props elkaar niet beïnvloeden.
function Seed.derive(name)
	local s = Seed.get()
	for i = 1, #name do
		s = (s + name:byte(i) * (i * 131 + 17)) % 9007199254740
	end
	return math.floor(s)
end

--- Chunk-index (kan negatief zijn) uit een wereldpositie.
function Seed.chunkOf(x, z)
	return math.floor(x / Seed.CHUNK_SIZE), math.floor(z / Seed.CHUNK_SIZE)
end

--- Middelpunt van een chunk in wereldcoördinaten.
function Seed.chunkCenter(cx, cz)
	return (cx + 0.5) * Seed.CHUNK_SIZE, (cz + 0.5) * Seed.CHUNK_SIZE
end

--- Stabiele string-key voor opslag/cache: "12,-4".
function Seed.chunkKey(cx, cz)
	return tostring(cx) .. "," .. tostring(cz)
end

--- Sector + lokale positie (Virtual Sector Coordinates).
function Seed.toSector(x, z)
	local sx = math.floor(x / Seed.SECTOR_SIZE)
	local sz = math.floor(z / Seed.SECTOR_SIZE)
	local localX = x - sx * Seed.SECTOR_SIZE
	local localZ = z - sz * Seed.SECTOR_SIZE
	return sx, sz, localX, localZ
end

--- Terug naar absolute wereldcoördinaten.
function Seed.fromSector(sx, sz, localX, localZ)
	return sx * Seed.SECTOR_SIZE + localX, sz * Seed.SECTOR_SIZE + localZ
end

--- Is deze positie binnen de beloofde 10 quadriljoen studs?
function Seed.insideWorldLimit(x, z)
	local limit = 10000000000000000
	return math.abs(x) <= limit and math.abs(z) <= limit
end

--- Handige weergave voor de HUD: "Sector 3,-2  (lokaal 812, 44)".
function Seed.describe(x, z)
	local sx, sz, lx, lz = Seed.toSector(x, z)
	return string.format("Sector %d,%d  •  lokaal %.0f,%.0f", sx, sz, lx, lz)
end

return Seed
