#!/usr/bin/env bash
# Draait alle tests die zonder Roblox Studio werken.
set -u
cd "$(dirname "$0")/.."
status=0

run() {
	printf '\n=== %s ===\n' "$1"
	shift
	if python3 "$@" > /tmp/test_out.txt 2>&1; then
		tail -3 /tmp/test_out.txt
	else
		cat /tmp/test_out.txt
		status=1
	fi
}

run "woorden-matcher (typo's, synoniemen, level-gating)" tools/test_fuzzy.py
run "alle 10.001 woorden exact" tools/test_corpus.py
run "verb-engine: elk woord doet echt iets" tools/test_verbs.py
run "plugin: pad-classificatie + manifest" tools/test_plugin.py
run "plugin: echte start met nagebootste Studio" tools/test_plugin_runtime.py
run "Roblox-API: geen onbestaande eigenschappen" tools/test_api.py
run "laadscherm: fadet en ruimt zichzelf op" tools/test_loading.py
run "place: scriptstructuur" tools/test_place.py

if [ "$status" -eq 0 ]; then
	echo -e "\nAlles groen."
else
	echo -e "\nEr zijn tests gefaald."
fi
exit "$status"
