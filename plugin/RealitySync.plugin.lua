--[[
	RealitySync.plugin.lua  —  Studio-plugin: GitHub -> Studio, zonder CLI

	Wat het doet:
	  1. haalt plugin/manifest.json uit jouw repo (raw.githubusercontent.com)
	  2. leest de lijst met bestanden + waar ze heen moeten
	  3. haalt elk .lua bestand op en zet het als Script/LocalScript/ModuleScript
	     op de juiste plek in de DataModel
	  4. slaat bestanden over die al identiek zijn (dus 2x klikken is veilig)

	Installeren:
	  Studio -> Plugins-tab -> "Plugins Folder" -> zet dit bestand erin als
	  RealitySync.plugin.lua (of: rechtermuisknop in Explorer -> Save as Local Plugin)

	Waarom manifest.json en niet de GitHub API?
	  De API is gelimiteerd tot 60 verzoeken per uur per IP. Een manifest in de
	  repo heeft die limiet niet en werkt ook als de API even niet bereikbaar is.
]]

local P = {}

-- ===========================================================================
-- DEEL 1: pure logica (geen Roblox-API, dus testbaar met tools/test_plugin.py)
-- ===========================================================================

--- Bepaalt klasse + doelmap uit een relatief pad.
--- "src/shared/Fuzzy.lua"            -> ReplicatedStorage.shared + ModuleScript
--- "src/server/Main.server.lua"      -> ServerScriptService + Script
--- "src/client/Hud.client.lua"       -> StarterPlayer.StarterPlayerScripts + LocalScript
function P.classify(relPath)
	if type(relPath) ~= "string" then
		return nil
	end
	local root, rest = relPath:match("^src/([^/]+)/(.+)$")
	if not root then
		return nil
	end
	if not rest:match("%.lua$") then
		return nil
	end

	local className = "ModuleScript"
	local stripped = rest
	if stripped:match("%.server%.lua$") then
		className = "Script"
		stripped = stripped:gsub("%.server%.lua$", "")
	elseif stripped:match("%.client%.lua$") then
		className = "LocalScript"
		stripped = stripped:gsub("%.client%.lua$", "")
	else
		stripped = stripped:gsub("%.lua$", "")
	end

	local segments = {}
	for segment in stripped:gmatch("[^/]+") do
		segments[#segments + 1] = segment
	end
	if #segments == 0 then
		return nil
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

	-- voeg de doelmap toe aan de segments (behalve de laatste = de naam)
	local chain = {}
	for _, segment in ipairs(target) do
		chain[#chain + 1] = segment
	end
	local name = segments[#segments]
	for i = 1, #segments - 1 do
		chain[#chain + 1] = segments[i]
	end

	return {
		className = className,
		name = name,
		chain = chain,
		path = relPath,
	}
end

--- Filtert een manifest-lijst en maakt er een plan van.
function P.planFromManifest(manifest)
	local plan = {}
	if type(manifest) ~= "table" or type(manifest.files) ~= "table" then
		return plan
	end
	for _, entry in ipairs(manifest.files) do
		if type(entry) == "table" and type(entry.path) == "string" then
			local info = P.classify(entry.path)
			if info then
				plan[#plan + 1] = info
			end
		end
	end
	table.sort(plan, function(a, b)
		return a.path < b.path
	end)
	return plan
end

--- Telt hoeveel regels code erin zitten (voor de preview).
function P.countLines(sources)
	local total = 0
	for _, source in pairs(sources or {}) do
		for _ in tostring(source):gmatch("\n") do
			total = total + 1
		end
		total = total + 1
	end
	return total
end

--- raw.githubusercontent URL voor één bestand.
function P.rawUrl(repo, branch, path)
	return string.format("https://raw.githubusercontent.com/%s/%s/%s", repo, branch, path)
end

--- Fallback-URL via de GitHub API (werkt ook als raw.githubusercontent.com
--- een branch met een "/" erin verkeerd uitlegt).
function P.apiContentsUrl(repo, branch, path)
	return string.format("https://api.github.com/repos/%s/contents/%s?ref=%s", repo, path, branch)
end

--- Verwachte manifest-locatie.
function P.manifestUrl(repo, branch)
	return P.rawUrl(repo, branch, "plugin/manifest.json")
end

-- ===========================================================================
-- DEEL 2: Roblox-glue (alleen actief binnen Studio)
-- ===========================================================================

if plugin ~= nil and game ~= nil then
	print("[RealitySync] plugin geladen — GUI wordt opgebouwd…")

	local okSetup, setupError = pcall(function()
	print("[RealitySync] stap 1/4: toolbar")

	local HttpService = game:GetService("HttpService")

	local DEFAULTS = {
		repo = "Ven1x-cloud/just-a-new-one",
		branch = "arena/565bd773-just-a-new-one",
	}

	pcall(function()
		HttpService.HttpEnabled = true -- plugins mogen dit zelf zetten
	end)

	local function httpGet(url, accept)
		local ok, response = pcall(function()
			return HttpService:RequestAsync({
				Url = url,
				Method = "GET",
				Headers = {
					["Accept"] = accept or "application/json",
					["Cache-Control"] = "no-cache",
				},
			})
		end)
		if not ok then
			return nil, tostring(response)
		end
		if not response.Success then
			return nil, string.format("HTTP %d voor %s", response.StatusCode, url)
		end
		return response.Body
	end

	--- Haalt één bestand op: eerst raw (snel, geen limiet), dan de API.
	local function fetchFile(repo, branch, path)
		local body, err = httpGet(P.rawUrl(repo, branch, path), "text/plain")
		if body then
			return body
		end
		local apiBody, apiErr = httpGet(P.apiContentsUrl(repo, branch, path), "application/vnd.github.raw")
		if apiBody then
			return apiBody
		end
		return nil, tostring(err) .. " / " .. tostring(apiErr)
	end

	-- === GUI ===============================================================
	local toolbar = plugin:CreateToolbar("REALITY 10001")
	local toolbarButton = toolbar:CreateButton("Sync van GitHub", "Haal de nieuwste code uit de repo", "rbxassetid://14978048121")

	local widgetInfo = DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Right, true, false, 420, 560, 380, 420)
	print("[RealitySync] stap 2/4: widget")
	local widget = plugin:CreateDockWidgetPluginGui("RealitySyncWidget", widgetInfo)
	widgetRef = widget
	widget.Title = "REALITY 10001 · GitHub Sync"

	print("[RealitySync] stap 3/4: GUI-elementen")
	local root = Instance.new("Frame")
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = Color3.fromRGB(22, 24, 30)
	root.BorderSizePixel = 0
	root.Parent = widget

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 12)
	padding.PaddingBottom = UDim.new(0, 12)
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = root

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = root

	local function label(text, size, bold)
		local textLabel = Instance.new("TextLabel")
		textLabel.Size = UDim2.new(1, 0, 0, size or 18)
		textLabel.BackgroundTransparency = 1
		textLabel.Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham
		textLabel.TextSize = 13
		textLabel.TextColor3 = Color3.fromRGB(225, 232, 245)
		textLabel.TextXAlignment = Enum.TextXAlignment.Left
		textLabel.Text = text
		textLabel.Parent = root
		return textLabel
	end

	local function textBox(default, placeholder)
		local box = Instance.new("TextBox")
		box.Size = UDim2.new(1, 0, 0, 28)
		box.BackgroundColor3 = Color3.fromRGB(34, 38, 48)
		box.BorderSizePixel = 0
		box.Font = Enum.Font.Code
		box.TextSize = 12
		box.TextColor3 = Color3.fromRGB(220, 230, 245)
		box.PlaceholderText = placeholder
		box.Text = default
		box.ClearTextOnFocus = false
		box.TextXAlignment = Enum.TextXAlignment.Left
		box.Parent = root

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 6)
		corner.Parent = box
		return box
	end

	local function makeButton(text, color, order)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, 0, 0, 34)
		btn.BackgroundColor3 = color
		btn.BorderSizePixel = 0
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 14
		btn.TextColor3 = Color3.fromRGB(16, 18, 22)
		btn.Text = text
		btn.LayoutOrder = order or 0
		btn.Parent = root

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = btn
		return btn
	end

	label("REALITY 10001 · GitHub → Studio", 22, true)
	label("Repo (eigenaar/naam)", 14)
	local repoBox = textBox(DEFAULTS.repo, "Ven1x-cloud/just-a-new-one")
	label("Branch", 14)
	local branchBox = textBox(DEFAULTS.branch, "main")

	local dryRun = Instance.new("TextButton")
	dryRun.Size = UDim2.new(1, 0, 0, 28)
	dryRun.BackgroundColor3 = Color3.fromRGB(34, 38, 48)
	dryRun.BorderSizePixel = 0
	dryRun.Font = Enum.Font.Code
	dryRun.TextSize = 12
	dryRun.TextColor3 = Color3.fromRGB(180, 200, 225)
	dryRun.Text = "[ ] Alleen controleren (niets plaatsen)"
	dryRun.Parent = root

	local syncButton = makeButton("1. Sync nu", Color3.fromRGB(110, 200, 255), 1)
	local worldButton = makeButton("2. Maak spawn + lighting", Color3.fromRGB(150, 230, 160), 2)

	local log = Instance.new("ScrollingFrame")
	log.Size = UDim2.new(1, 0, 1, -330)
	log.BackgroundColor3 = Color3.fromRGB(14, 16, 20)
	log.BorderSizePixel = 0
	log.ScrollBarThickness = 6
	log.CanvasSize = UDim2.new(0, 0, 0, 0)
	log.AutomaticCanvasSize = Enum.AutomaticSize.Y
	log.Parent = root

	local logCorner = Instance.new("UICorner")
	logCorner.CornerRadius = UDim.new(0, 6)
	logCorner.Parent = log

	local logPadding = Instance.new("UIPadding")
	logPadding.PaddingTop = UDim.new(0, 8)
	logPadding.PaddingLeft = UDim.new(0, 10)
	logPadding.PaddingRight = UDim.new(0, 10)
	logPadding.Parent = log

	local logLayout = Instance.new("UIListLayout")
	logLayout.Padding = UDim.new(0, 2)
	logLayout.Parent = log

	local function write(text, color)
		local line = Instance.new("TextLabel")
		line.Size = UDim2.new(1, 0, 0, 16)
		line.BackgroundTransparency = 1
		line.Font = Enum.Font.Code
		line.TextSize = 12
		line.TextColor3 = color or Color3.fromRGB(190, 205, 225)
		line.TextXAlignment = Enum.TextXAlignment.Left
		line.Text = text
		line.Parent = log
		print("[RealitySync] " .. text)
	end

	-- === sync ==============================================================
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
			-- eerst kijken of het al bestaat (StarterPlayerScripts is bijvoorbeeld
			-- geen Service maar een kind van StarterPlayer)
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

	local function installOne(info, source, dry)
		local parent = resolveParent(info.chain)
		local existing = parent:FindFirstChild(info.name)

		if existing then
			if not existing:IsA("LuaSourceContainer") then
				return "conflict"
			end
			if existing.Source == source then
				return "same"
			end
			if not dry then
				existing.Source = source
			end
			return "updated"
		end

		if dry then
			return "new"
		end

		local instance = Instance.new(info.className)
		instance.Name = info.name
		instance.Source = source
		instance.Parent = parent
		return "created"
	end

	local function runSync()
		local repo = repoBox.Text:gsub("%s", "")
		local branch = branchBox.Text:gsub("%s", "")
		local dry = dryRun.Text:find("%[x%]") ~= nil

		for _, child in ipairs(log:GetChildren()) do
			if child:IsA("TextLabel") then
				child:Destroy()
			end
		end

		write("manifest ophalen…", Color3.fromRGB(150, 200, 255))
		local body, err = fetchFile(repo, branch, "plugin/manifest.json")
		if not body then
			write("Mislukt: " .. tostring(err), Color3.fromRGB(255, 120, 120))
			write("Controleer of plugin/manifest.json in de repo staat.", Color3.fromRGB(255, 160, 120))
			return
		end

		local ok, manifest = pcall(function()
			return HttpService:JSONDecode(body)
		end)
		if not ok then
			write("manifest.json is geen geldige JSON.", Color3.fromRGB(255, 120, 120))
			return
		end

		local plan = P.planFromManifest(manifest)
		if #plan == 0 then
			write("Geen bestanden in het manifest.", Color3.fromRGB(255, 120, 120))
			return
		end

		write(string.format("%d bestanden gevonden (versie %s)", #plan, tostring(manifest.version or "?")),
			Color3.fromRGB(150, 230, 170))

		local stats = { created = 0, updated = 0, same = 0, conflict = 0, failed = 0 }
		for i, info in ipairs(plan) do
			local source, fetchErr = fetchFile(repo, branch, info.path)
			if not source then
				stats.failed = stats.failed + 1
				write(string.format("✗ %s — %s", info.path, tostring(fetchErr)), Color3.fromRGB(255, 120, 120))
			else
				local result = installOne(info, source, dry)
				stats[result] = (stats[result] or 0) + 1
				local color = Color3.fromRGB(190, 205, 225)
				if result == "created" then
					color = Color3.fromRGB(150, 230, 170)
				elseif result == "updated" then
					color = Color3.fromRGB(255, 220, 130)
				elseif result == "conflict" then
					color = Color3.fromRGB(255, 140, 120)
				end
				local prefix = ({ created = "+", updated = "~", same = "=", conflict = "!", failed = "x" })[result] or "?"
				write(string.format("%s %s  (%s)", prefix, info.path, result), color)
			end
			if i % 5 == 0 then
				task.wait() -- Studio blijft ademen
			end
		end

		write("", Color3.fromRGB(0, 0, 0))
		write(string.format(
			"Klaar: %d nieuw, %d bijgewerkt, %d ongewijzigd, %d conflicten, %d fouten.%s",
			stats.created, stats.updated, stats.same, stats.conflict, stats.failed,
			dry and "  (dry-run: niets geplaatst)" or ""
		), Color3.fromRGB(150, 230, 170))
		if stats.conflict > 0 then
			write("Let op: een bestaand object met die naam is geen script (bv. een Folder).",
				Color3.fromRGB(255, 190, 120))
		end
	end

	-- === wereld-hulpje =====================================================
	local function makeWorld()
		local workspaceService = game:GetService("Workspace")
		local lighting = game:GetService("Lighting")

		local spawn = workspaceService:FindFirstChildOfClass("SpawnLocation")
		if not spawn then
			spawn = Instance.new("SpawnLocation")
			spawn.Name = "Spawn"
			spawn.Size = Vector3.new(60, 1, 60)
			spawn.Position = Vector3.new(0, 0, 0)
			spawn.Anchored = true
			spawn.Neutral = true
			spawn.Material = Enum.Material.Neon
			spawn.Color = Color3.fromRGB(90, 120, 255)
			spawn.Parent = workspaceService
			write("+ SpawnLocation op (0,0,0)", Color3.fromRGB(150, 230, 170))
		else
			write("= SpawnLocation bestaat al", Color3.fromRGB(190, 205, 225))
		end

		lighting.ClockTime = 14.5
		lighting.Brightness = 2.4
		lighting.GlobalShadows = true
		lighting.EnvironmentDiffuseScale = 0.45
		write("+ Lighting ingesteld (14:30, helder)", Color3.fromRGB(150, 230, 170))

		write("Klaar. Druk op Play; de server bouwt zelf de chunk-wereld.", Color3.fromRGB(150, 200, 255))
	end

	dryRun.MouseButton1Click:Connect(function()
		if dryRun.Text:find("%[x%]") then
			dryRun.Text = "[ ] Alleen controleren (niets plaatsen)"
		else
			dryRun.Text = "[x] Alleen controleren (niets plaatsen)"
		end
	end)

	syncButton.MouseButton1Click:Connect(function()
		syncButton.Text = "Bezig…"
		local ok, err = pcall(runSync)
		if not ok then
			write("Fout: " .. tostring(err), Color3.fromRGB(255, 120, 120))
		end
		syncButton.Text = "1. Sync nu"
	end)

	worldButton.MouseButton1Click:Connect(function()
		local ok, err = pcall(makeWorld)
		if not ok then
			write("Fout: " .. tostring(err), Color3.fromRGB(255, 120, 120))
		end
	end)

	toolbarButton.Click:Connect(function()
		widget.Enabled = not widget.Enabled
	end)

	print("[RealitySync] stap 4/4: klaar")
	write("Klaar om te syncen.", Color3.fromRGB(150, 200, 255))
	write("Repo: " .. DEFAULTS.repo, Color3.fromRGB(150, 165, 190))
	write("Branch: " .. DEFAULTS.branch, Color3.fromRGB(150, 165, 190))

	end) -- pcall

	if not okSetup then
		warn("[RealitySync] kon de GUI niet opbouwen: " .. tostring(setupError))
		-- nooit een leeg paneel achterlaten: toon de fout in de widget zelf
		local okFallback = pcall(function()
			local info = DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Right, true, false, 420, 400, 380, 300)
			local widget = widgetRef or plugin:CreateDockWidgetPluginGui("RealitySyncWidget", info)
			widget.Title = "RealitySync — fout"
			for _, child in ipairs(widget:GetChildren()) do
				child:Destroy()
			end
			local frame = Instance.new("Frame")
			frame.Size = UDim2.fromScale(1, 1)
			frame.BackgroundColor3 = Color3.fromRGB(60, 20, 20)
			frame.BorderSizePixel = 0
			frame.Parent = widget

			local text = Instance.new("TextLabel")
			text.Size = UDim2.new(1, -20, 1, -20)
			text.Position = UDim2.fromOffset(10, 10)
			text.BackgroundTransparency = 1
			text.Font = Enum.Font.Code
			text.TextSize = 12
			text.TextColor3 = Color3.fromRGB(255, 210, 210)
			text.TextWrapped = true
			text.TextXAlignment = Enum.TextXAlignment.Left
			text.TextYAlignment = Enum.TextYAlignment.Top
			text.Text = "Plugin-fout:\n" .. tostring(setupError)
			text.Parent = frame
		end)
		if not okFallback then
			warn("[RealitySync] kon ook het foutpaneel niet maken: " .. tostring(setupError))
		end
	else
		print("[RealitySync] klaar. Toolbar 'REALITY 10001' → knop 'Sync van GitHub'.")
	end
end

return P
