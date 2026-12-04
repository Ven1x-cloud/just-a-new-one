--[[
	CommandBarSync.lua  —  Noodoplossing zonder plugin-installatie

	GEBRUIK:
	  1. Open je place in Studio.
	  2. View -> Command Bar (verschijnt onderin).
	  3. Open dit bestand, selecteer ALLES (Ctrl+A), kopieer (Ctrl+C).
	  4. Plak in de Command Bar en druk op Enter.
	  5. Wacht tot "[Sync] klaar" in Output staat. Daarna: Play.

	Wat het doet: exact hetzelfde als de plugin, maar eenmalig en zonder
	installatie. Het haalt plugin/manifest.json + alle src-bestanden van GitHub
	en zet ze als Script/ModuleScript/LocalScript in de huidige place.

	Let op: dit draait ÉÉN keer. Bij een nieuwe versie plak je het opnieuw.
]]

local REPO = "Ven1x-cloud/just-a-new-one"
local BRANCH = "arena/565bd773-just-a-new-one"

local HttpService = game:GetService("HttpService")
pcall(function()
	HttpService.HttpEnabled = true
end)

local function fetch(path)
	local rawUrl = string.format("https://raw.githubusercontent.com/%s/%s/%s", REPO, BRANCH, path)
	local ok, body = pcall(function()
		return HttpService:GetAsync(rawUrl, true)
	end)
	if ok and body then
		return body
	end
	local apiUrl = string.format("https://api.github.com/repos/%s/contents/%s?ref=%s", REPO, path, BRANCH)
	local ok2, body2 = pcall(function()
		return HttpService:RequestAsync({
			Url = apiUrl,
			Method = "GET",
			Headers = { Accept = "application/vnd.github.raw" },
		})
	end)
	if ok2 and body2 and body2.Success then
		return body2.Body
	end
	return nil
end

local function classify(path)
	local root, rest = path:match("^src/([^/]+)/(.+)$")
	if not root or not rest:match("%.lua$") then
		return nil
	end
	local className = "ModuleScript"
	if rest:match("%.server%.lua$") then
		className = "Script"
		rest = rest:gsub("%.server%.lua$", "")
	elseif rest:match("%.client%.lua$") then
		className = "LocalScript"
		rest = rest:gsub("%.client%.lua$", "")
	else
		rest = rest:gsub("%.lua$", "")
	end
	local segments = {}
	for segment in rest:gmatch("[^/]+") do
		segments[#segments + 1] = segment
	end
	local target
	if root == "shared" then
		target = { "ReplicatedStorage", "shared" }
	elseif root == "server" then
		target = { "ServerScriptService" }
	elseif root == "client" then
		target = { "StarterPlayer", "StarterPlayerScripts" }
	else
		return nil
	end
	local chain = {}
	for _, segment in ipairs(target) do
		chain[#chain + 1] = segment
	end
	for i = 1, #segments - 1 do
		chain[#chain + 1] = segments[i]
	end
	return { className = className, name = segments[#segments], chain = chain }
end

local function ensureFolder(parent, name)
	local existing = parent:FindFirstChild(name)
	if existing then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local function resolveParent(chain)
	local node = game
	for _, segment in ipairs(chain) do
		local child = node:FindFirstChild(segment)
		if child then
			node = child
		else
			local ok, service = pcall(function()
				return game:GetService(segment)
			end)
			if ok and service then
				node = service
			else
				node = ensureFolder(node, segment)
			end
		end
	end
	return node
end

print("[Sync] manifest ophalen…")
local manifestBody = fetch("plugin/manifest.json")
if not manifestBody then
	warn("[Sync] kon plugin/manifest.json niet ophalen. Controleer REPO/BRANCH bovenin dit script.")
	return
end

local manifest = HttpService:JSONDecode(manifestBody)
print(string.format("[Sync] %d bestanden in manifest (v%s)", #manifest.files, tostring(manifest.version)))

local created, updated, same, failed = 0, 0, 0, 0
for index, entry in ipairs(manifest.files) do
	local info = classify(entry.path)
	if info then
		local source = fetch(entry.path)
		if source then
			local parent = resolveParent(info.chain)
			local existing = parent:FindFirstChild(info.name)
			if existing and existing:IsA("LuaSourceContainer") then
				if existing.Source == source then
					same = same + 1
				else
					existing.Source = source
					updated = updated + 1
				end
			elseif existing then
				warn("[Sync] conflict: " .. info.name .. " bestaat al en is geen script")
				failed = failed + 1
			else
				local instance = Instance.new(info.className)
				instance.Name = info.name
				instance.Source = source
				instance.Parent = parent
				created = created + 1
			end
		else
			failed = failed + 1
			warn("[Sync] kon niet ophalen: " .. entry.path)
		end
	end
	if index % 5 == 0 then
		task.wait()
	end
end

-- spawnpunt + verlichting (eenmalig)
local workspaceService = game:GetService("Workspace")
if not workspaceService:FindFirstChildOfClass("SpawnLocation") then
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Size = Vector3.new(60, 1, 60)
	spawn.Position = Vector3.new(0, 0, 0)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Parent = workspaceService
	print("[Sync] SpawnLocation gemaakt op (0,0,0)")
end

print(string.format("[Sync] klaar: %d nieuw, %d bijgewerkt, %d ongewijzigd, %d fouten.",
	created, updated, same, failed))
print("[Sync] Druk nu op Play. De server bouwt de chunk-wereld rond de spawn.")
