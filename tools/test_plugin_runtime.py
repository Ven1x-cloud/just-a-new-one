#!/usr/bin/env python3
"""Draait de plugin met een nagebootste Studio-API en toont de echte fout."""
import os, sys, lupa

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)

lua = lupa.LuaRuntime(unpack_returned_tuples=True)

# warnings/prints opvangen
logs = []
lua.execute('_G.__logs = {}')
lua.execute('''
local realPrint = print
function print(...)
	local parts = {}
	for i = 1, select("#", ...) do
		parts[#parts + 1] = tostring(select(i, ...))
	end
	table.insert(_G.__logs, table.concat(parts, " "))
end
function warn(...)
	local parts = {}
	for i = 1, select("#", ...) do
		parts[#parts + 1] = tostring(select(i, ...))
	end
	table.insert(_G.__logs, "WARN " .. table.concat(parts, " "))
end
''')

mock = lua.eval("function() return (loadfile('tools/plugin_mock.lua'))() end")()
print("mock geladen")

source = open("plugin/RealitySync.plugin.lua", encoding="utf-8").read()
runner = lua.eval('''
function(source)
	local chunk, compileError = load(source, "plugin")
	if not chunk then
		return false, "compile: " .. tostring(compileError)
	end
	local ok, err = xpcall(function()
		chunk()
	end, function(e)
		return tostring(e) .. "\\n" .. debug.traceback("", 2)
	end)
	return ok, err
end
''')

ok, err = runner(source)
print("plugin uitgevoerd:", ok)
if not ok:
    print(err)

logs_lua = lua.eval("function() return _G.__logs end")()
print("\n--- Output ---")
if logs_lua is not None:
    for i in range(1, len(logs_lua) + 1):
        print(" ", logs_lua[i])

widget = mock.widget
if widget is not None:
    children = lua.eval("function(w) return #w._props.Children end")(widget)
    print(f"\nwidget bestaat, {children} directe kinderen")
    def describe(node, depth=0):
        kids = lua.eval("function(n) return n._props.Children end")(node)
        for i in range(1, len(kids) + 1):
            child = kids[i]
            name = lua.eval("function(c) return c._props.Name end")(child)
            cls = lua.eval("function(c) return c._props.ClassName end")(child)
            print("   " * depth + f"- {name} ({cls})")
            if depth < 1:
                describe(child, depth + 1)
    describe(widget)

if not ok:
    print("\nPLUGIN CRASHT — dat mag niet.")
    sys.exit(1)

# controleer dat de widget echt gevuld is
children = lua.eval("function(w) return #w._props.Children end")(mock.widget)
if children < 1:
    print("\nlege widget — GUI niet opgebouwd")
    sys.exit(1)
print("\nplugin start zonder fouten en vult de widget.")
