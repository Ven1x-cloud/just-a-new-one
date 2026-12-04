--[[
	plugin_mock.lua  —  Een minimale namaak-Studio zodat we de plugin kunnen
	Draaien zonder Roblox. Alleen wat de plugin echt gebruikt.

	Wordt door tools/test_plugin_runtime.py geladen vóór de plugin zelf.
]]

local M = {}

-- === Enum =================================================================
local enumItemMeta = {
	__tostring = function(self)
		return "Enum." .. self.category .. "." .. self.name
	end,
}

local function enumItem(category, name)
	return setmetatable({ category = category, name = name, Name = name, Value = 0 }, enumItemMeta)
end

Enum = setmetatable({}, {
	__index = function(_, category)
		return setmetatable({}, {
			__index = function(_, name)
				return enumItem(category, name)
			end,
		})
	end,
})

-- === Datatypes ============================================================
local function makeDatatype(name, fields)
	return setmetatable({}, {
		__index = function(_, key)
			return function(...)
				local args = { ... }
				local value = { __type = name }
				for index, field in ipairs(fields) do
					value[field] = args[index]
				end
				return value
			end
		end,
		__tostring = function()
			return name
		end,
	})
end

UDim = makeDatatype("UDim", { "Scale", "Offset" })
UDim2 = setmetatable({}, {
	__index = function(_, key)
		if key == "new" then
			return function(xs, xo, ys, yo)
				return { __type = "UDim2", X = { Scale = xs, Offset = xo }, Y = { Scale = ys, Offset = yo } }
			end
		elseif key == "fromScale" then
			return function(x, y)
				return { __type = "UDim2", X = { Scale = x, Offset = 0 }, Y = { Scale = y, Offset = 0 } }
			end
		elseif key == "fromOffset" then
			return function(x, y)
				return { __type = "UDim2", X = { Scale = 0, Offset = x }, Y = { Scale = 0, Offset = y } }
			end
		end
		return nil
	end,
})

Vector2 = makeDatatype("Vector2", { "X", "Y" })

Color3 = setmetatable({}, {
	__index = function(_, key)
		if key == "fromRGB" then
			return function(r, g, b)
				return { __type = "Color3", R = r, G = g, B = b }
			end
		elseif key == "new" then
			return function(r, g, b)
				return { __type = "Color3", R = r, G = g, B = b }
			end
		end
		return nil
	end,
})

DockWidgetPluginGuiInfo = {
	new = function(...)
		return { __type = "DockWidgetPluginGuiInfo", args = { ... } }
	end,
}

-- === Instances ============================================================
local eventMeta = {
	Connect = function(self, fn)
		self.handlers[#self.handlers + 1] = fn
		return { Disconnect = function() end, Connected = true }
	end,
	Once = function(self, fn)
		self.handlers[#self.handlers + 1] = fn
		return { Disconnect = function() end, Connected = true }
	end,
	Wait = function() end,
}

local function newEvent(name)
	return setmetatable({ name = name, handlers = {} }, { __index = eventMeta })
end

local instanceMeta = {}
instanceMeta.__index = function(self, key)
	local props = rawget(self, "_props")
	local events = rawget(self, "_events")
	local methods = rawget(self, "_methods")

	if methods and methods[key] then
		return methods[key]
	end
	if events and events[key] then
		return events[key]
	end
	local value = props[key]
	if value ~= nil then
		return value
	end
	-- onbekende eigenschap: Studio geeft nil, maar wij willen een duidelijke
	-- foutmelding als de plugin iets gebruikt dat niet bestaat
	return nil
end

instanceMeta.__newindex = function(self, key, value)
	if key == "Parent" then
		local oldParent = rawget(self, "_props").Parent
		if oldParent and oldParent ~= value then
			local children = rawget(oldParent, "_props").Children
			for index, child in ipairs(children) do
				if child == self then
					table.remove(children, index)
					break
				end
			end
		end
		rawget(self, "_props").Parent = value
		if value then
			local children = rawget(value, "_props").Children
			children[#children + 1] = self
		end
		return
	end
	rawget(self, "_props")[key] = value
end

Instance = {}

function Instance.new(className)
	local self = setmetatable({}, instanceMeta)
	local props = {
		ClassName = className,
		Name = className,
		Parent = nil,
		Children = {},
	}
	rawset(self, "_props", props)
	rawset(self, "_events", {
		Click = newEvent("Click"),
		MouseButton1Click = newEvent("MouseButton1Click"),
		Activated = newEvent("Activated"),
		Touched = newEvent("Touched"),
		Changed = newEvent("Changed"),
		Destroying = newEvent("Destroying"),
		GetPropertyChangedSignal = nil,
	})
	rawset(self, "_methods", {
		IsA = function(_, other)
			return other == props.ClassName
		end,
		FindFirstChild = function(_, name)
			for _, child in ipairs(props.Children) do
				if child.Name == name then
					return child
				end
			end
			return nil
		end,
		FindFirstChildOfClass = function(_, className)
			for _, child in ipairs(props.Children) do
				if child.ClassName == className then
					return child
				end
			end
			return nil
		end,
		GetChildren = function()
			return props.Children
		end,
		GetDescendants = function()
			local out = {}
			local function walk(node)
				for _, child in ipairs(node._props.Children) do
					out[#out + 1] = child
					walk(child)
				end
			end
			walk(self)
			return out
		end,
		Destroy = function()
			self.Parent = nil
		end,
	})
	return self
end

-- === game =================================================================
local services = {}
local gameObject
gameObject = setmetatable({}, {
	__index = function(self, key)
		if key == "GetService" then
			return function(_, name)
				if not services[name] then
					local service = Instance.new(name)
					service.Name = name
					services[name] = service
				end
				return services[name]
			end
		elseif key == "FindFirstChild" then
			return function(_, name)
				return services[name]
			end
		elseif key == "HttpGet" or key == "HttpEnabled" then
			return nil
		end
		return nil
	end,
})

game = gameObject
workspace = Instance.new("Workspace")

-- HttpService mock die nooit echt het netwerk op gaat
services.HttpService = Instance.new("HttpService")
services.HttpService.RequestAsync = function(_, request)
	error("HTTP wordt niet gemockt (" .. tostring(request and request.Url) .. ")", 0)
end
services.HttpService.GetAsync = function()
	error("HTTP wordt niet gemockt", 0)
end
services.HttpService.JSONDecode = function()
	error("JSONDecode niet gemockt", 0)
end
services.HttpService.JSONEncode = function()
	error("JSONEncode niet gemockt", 0)
end

-- === plugin ===============================================================
local toolbar
toolbar = {
	CreateButton = function(_, name, tooltip, icon)
		local button = Instance.new("PluginToolbarButton")
		button.Name = name
		button.Tooltip = tooltip
		button.Icon = icon
		return button
	end,
}

plugin = {
	CreateToolbar = function(_, name)
		M.toolbarName = name
		return toolbar
	end,
	CreateDockWidgetPluginGui = function(_, id, info)
		local widget = Instance.new("DockWidgetPluginGui")
		widget.Name = id
		widget.Info = info
		M.widget = widget
		return widget
	end,
}

-- === task =================================================================
task = {
	wait = function()
		return 0
	end,
	delay = function(_, fn)
		fn()
	end,
	spawn = function(fn)
		fn()
	end,
}

M.newEvent = newEvent
M.emit = function(button)
	for _, handler in ipairs(button._events.Click.handlers) do
		handler()
	end
end

return M
