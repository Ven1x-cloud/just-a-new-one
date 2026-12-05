#!/usr/bin/env python3
"""Bewijst dat het laadscherm zichzelf altijd opruimt.

We snijden de fade/opruim-code uit LoadingScreen.client.lua en draaien hem in
een nagebootste Roblox-omgeving. De mock-TweenService gedraagt zich zoals de
echte: een eigenschap die het object niet heeft laat hem crashen.

Precies dat ging mis: een Frame heeft geen TextTransparency, de tween gooide
een fout, en het laadscherm bleef voor altijd staan.
"""
from __future__ import annotations

import pathlib
import sys

import lupa

ROOT = pathlib.Path(__file__).resolve().parent.parent
SCRIPT = ROOT / "src" / "client" / "LoadingScreen.client.lua"
text = SCRIPT.read_text(encoding="utf-8")

start_marker = "-- Fade alleen eigenschappen"
end_marker = "local function tryFinish()"
if start_marker not in text or end_marker not in text:
    print("kon de fade-code niet vinden in LoadingScreen.client.lua")
    sys.exit(1)

start = text.index(start_marker)
end = text.index(end_marker, start)
snippet = text[start:end]

HARNESS = """
local destroyed = false

local function make(class, props)
	local object = props or {}
	object._class = class
	object.IsA = function(self, name)
		if name == "GuiObject" then
			return self._class ~= "UIStroke"
		end
		return self._class == name
	end
	return object
end

gui = make("ScreenGui", { Enabled = true, Parent = true })
gui.GetDescendants = function()
	return {
		make("Frame", { BackgroundTransparency = 0 }),
		make("TextLabel", { TextTransparency = 0, BackgroundTransparency = 1 }),
		make("ImageLabel", { ImageTransparency = 0, BackgroundTransparency = 1 }),
		make("UIStroke", { Transparency = 0 }),
	}
end
gui.Destroy = function(self)
	destroyed = true
	self.Parent = nil
	print("  mock: laadscherm opgeruimd")
end

TweenService = {}
function TweenService:Create(object, info, props)
	for key in pairs(props) do
		if object[key] == nil then
			error(key .. " is not a valid member of " .. tostring(object._class))
		end
	end
	return { Play = function() end }
end

TweenInfo = { new = function()
	return {}
end }

task = {
	spawn = function(fn)
		fn()
	end,
	wait = function()
	end,
	delay = function(_, fn)
		fn()
	end,
}
"""

EPILOGUE = """
fadeOutAndDestroy(0.01)
assert(destroyed, "laadscherm is NIET opgeruimd")
print("OK: laadscherm fadet en verdwijnt")
"""

lua = lupa.LuaRuntime()
try:
    lua.execute(HARNESS + "\n" + snippet + "\n" + EPILOGUE)
except lupa.LuaError as error:
    print("laadscherm-test gefaald:", error)
    sys.exit(1)

print("laadscherm-test geslaagd (geen ongeldige tween-eigenschappen)")
