#!/usr/bin/env python3
"""Bouwt plugin/RealitySync.rbxmx — de betrouwbare manier om een lokale plugin
te installeren.

Waarom: Studio laadt uit de Plugins-map alleen .rbxm/.rbxmx modellen (en soms
.lua, afhankelijk van versie). Een .rbxmx met daarin één Script werkt altijd.
"""
import os, html

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)

source = open("plugin/RealitySync.plugin.lua", encoding="utf-8").read()

xml = f'''<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">
\t<Item class="Script" referent="RBX00000001">
\t\t<Properties>
\t\t\t<string name="Name">RealitySync</string>
\t\t\t<ProtectedString name="Source">{html.escape(source)}</ProtectedString>
\t\t\t<bool name="Disabled">false</bool>
\t\t\t<bool name="Archivable">true</bool>
\t\t</Properties>
\t</Item>
</roblox>
'''

open("plugin/RealitySync.rbxmx", "w", encoding="utf-8").write(xml)
print(f"plugin/RealitySync.rbxmx: {os.path.getsize('plugin/RealitySync.rbxmx') // 1024} KB")
