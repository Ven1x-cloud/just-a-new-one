--[[
	Remotes.lua  —  Alle client<->server kanalen op één plek.

	Waarom: losse RemoteEvents verspreid over scripts is de #1 oorzaak van
	"welke remote luistert hier naar?". Alles heeft nu één naam en één eigenaar.

	Naamconventie:  <Systeem>/<Actie>
	  RealityBar/Cast        client -> server   (raw tekst)
	  RealityBar/Result      server -> client   (cast / suggest / locked)
	  RealityBar/Charges     server -> client   (cooldown + charges)
	  RealityBar/Autocomplete client -> server   (optioneel, voor live hints)
	  Player/State           server -> client   (level, xp, currency, kills)
	  World/Seed             server -> client   (ServerSeed voor de UI)
	  World/ChunkInfo        server -> client   (debug/kaart)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = {}

local FOLDER_NAME = "Remotes"

local function getFolder()
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
	end
	return folder
end

local cache = {}

local function remote(className, name)
	local key = className .. "/" .. name
	local existing = cache[key]
	if existing and existing.Parent then
		return existing
	end
	local folder = getFolder()
	local path = string.split(name, "/")
	local parent = folder
	for i = 1, #path - 1 do
		local segment = path[i]
		local child = parent:FindFirstChild(segment)
		if not child then
			child = Instance.new("Folder")
			child.Name = segment
			child.Parent = parent
		end
		parent = child
	end
	local leaf = path[#path]
	local instance = parent:FindFirstChild(leaf)
	if not instance then
		instance = Instance.new(className)
		instance.Name = leaf
		instance.Parent = parent
	end
	cache[key] = instance
	return instance
end

--- Server-side: maakt de remote aan en geeft hem terug.
function Remotes.serverEvent(name)
	return remote("RemoteEvent", name)
end

--- Server-side: RemoteFunction (voor autocomplete / data-opvragen).
function Remotes.serverFunction(name)
	return remote("RemoteFunction", name)
end

--- Client-side: pakt een remote die de server al heeft aangemaakt.
function Remotes.get(className, name)
	local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME, 10)
	if not folder then
		return nil
	end
	local path = string.split(name, "/")
	local node = folder
	for i = 1, #path do
		node = node:WaitForChild(path[i], 10)
		if not node then
			return nil
		end
	end
	if node:IsA(className) then
		return node
	end
	return nil
end

--- Maakt alle remotes aan (server start). Client hoeft dan alleen te wachten.
function Remotes.initServer()
	local events = {
		"RealityBar/Cast",
		"RealityBar/Result",
		"RealityBar/Charges",
		"RealityBar/Hint",
		"Player/State",
		"World/Seed",
		"World/ChunkInfo",
		"Effects/Announce",
		"Boot/Progress",
		"Debug/SpawnNpc",
	}
	for _, name in ipairs(events) do
		Remotes.serverEvent(name)
	end
	Remotes.serverFunction("RealityBar/Autocomplete")
	Remotes.serverFunction("Player/GetState")
end

return Remotes
