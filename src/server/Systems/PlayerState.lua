--[[
	PlayerState.lua  —  Alles wat de server van één speler bijhoudt

	  • wordLevel / xp        -> welke woorden je mag typen
	  • charges (max 3)       -> Reality Bar
	  • nextChargeAt          -> cooldown per charge (30s)
	  • currency              -> shop & base-upgrades
	  • kills / deaths        -> scorebord
	  • activeEffects         -> welke effecten lopen er nu op jou

	De client krijgt alleen een samenvatting via Player/State. Nooit de seed of
	interne timers.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Config = require(game:GetService("ReplicatedStorage").shared.Config)

local PlayerState = {}
PlayerState.__index = PlayerState

local store = {} -- [Player] = state

local STATE_EVENT_NAME = "Player/State"

local function remoteEvent()
	local folder = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
	local playerFolder = folder and folder:FindFirstChild("Player")
	return playerFolder and playerFolder:FindFirstChild("State")
end

local function xpForLevel(level)
	-- 100 xp voor lvl 1, daarna meetkundig
	return math.floor(Config.WordLevel.xpPerLevel * (Config.WordLevel.xpGrowth ^ level))
end

PlayerState.xpForLevel = xpForLevel

function PlayerState.new(player)
	local self = setmetatable({}, PlayerState)
	self.player = player
	self.wordLevel = Config.WordLevel.startLevel
	self.xp = 0
	self.xpToNext = xpForLevel(0)
	self.charges = Config.RealityBar.maxCharges
	self.nextChargeAt = 0
	self.currency = 0
	self.kills = 0
	self.deaths = 0
	self.activeEffects = {}
	self.lastCastAt = 0
	self.stats = {
		wordsTyped = 0,
		wordsFuzzy = 0,
		wordsLocked = 0,
	}
	store[player] = self
	self:attach()
	self:push()
	return self
end

function PlayerState.get(player)
	return store[player]
end

function PlayerState.all()
	return store
end

--- Aantal beschikbare charges op dit moment (rekent de cooldown mee).
function PlayerState:availableCharges(now)
	now = now or workspace:GetServerTimeNow()
	if self.charges >= Config.RealityBar.maxCharges then
		return self.charges
	end
	if self.nextChargeAt == 0 then
		return self.charges
	end
	local gained = math.floor((now - self.nextChargeAt) / Config.RealityBar.chargeRegen)
	if gained > 0 then
		self.charges = math.min(Config.RealityBar.maxCharges, self.charges + gained)
		self.nextChargeAt = self.nextChargeAt + gained * Config.RealityBar.chargeRegen
		if self.charges >= Config.RealityBar.maxCharges then
			self.nextChargeAt = 0
		end
	end
	return self.charges
end

--- Verbruikt één charge. Retourneert false als er geen is.
function PlayerState:useCharge()
	local now = workspace:GetServerTimeNow()
	if self:availableCharges(now) <= 0 then
		return false
	end
	if self.charges >= Config.RealityBar.maxCharges then
		self.nextChargeAt = now + Config.RealityBar.chargeRegen
	end
	self.charges = self.charges - 1
	self.lastCastAt = now
	self:push()
	return true
end

--- Seconden tot de volgende charge (0 als vol).
function PlayerState:secondsToCharge(now)
	now = now or workspace:GetServerTimeNow()
	if self:availableCharges(now) >= Config.RealityBar.maxCharges then
		return 0
	end
	if self.nextChargeAt == 0 then
		return 0
	end
	return math.max(0, self.nextChargeAt - now)
end

function PlayerState:addXp(amount)
	if amount <= 0 then
		return
	end
	self.xp = self.xp + amount
	self.currency = self.currency + math.floor(amount * 0.5)
	while self.xp >= self.xpToNext and self.wordLevel < Config.WordLevel.maxLevel do
		self.xp = self.xp - self.xpToNext
		self.wordLevel = self.wordLevel + 1
		self.xpToNext = xpForLevel(self.wordLevel)
		self:announce(string.format("Word Level %d! Nieuwe woorden ontgrendeld.", self.wordLevel))
	end
	self:push()
end

function PlayerState:announce(text)
	local event = remoteEvent()
	if event then
		event:FireClient(self.player, { kind = "levelup", text = text })
	end
end

function PlayerState:push()
	local event = remoteEvent()
	if not event then
		return
	end
	event:FireClient(self.player, {
		kind = "sync",
		wordLevel = self.wordLevel,
		xp = self.xp,
		xpToNext = self.xpToNext,
		charges = self.charges,
		maxCharges = Config.RealityBar.maxCharges,
		secondsToCharge = self:secondsToCharge(),
		currency = self.currency,
		kills = self.kills,
		deaths = self.deaths,
	})
end

--- Attribuut op de speler zetten zodat de client (en andere scripts) het weten.
function PlayerState:attach()
	self.player:SetAttribute("WordLevel", self.wordLevel)
	self.player:SetAttribute("Currency", self.currency)
	self.player:SetAttribute("Charges", self.charges)
	Players.PlayerRemoving:Connect(function(leaving)
		if leaving == self.player then
			store[leaving] = nil
		end
	end)
end

--- Cooldown-teller: elke seconde pushen zodat de UI vloeiend aftelt.
function PlayerState.startClock()
	task.spawn(function()
		while true do
			task.wait(1)
			for _, state in pairs(store) do
				if state.player.Parent then
					state:availableCharges()
					state:push()
				end
			end
		end
	end)
end

return PlayerState
