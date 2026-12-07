#!/usr/bin/env bash
# Copy baked data into the Godot project (res://data). Run after bake_weather.py.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p godot/data
cp data/baked/weather-*.json godot/data/
cp data/polar/cruising-cat-46-estimate.csv godot/data/cruising-cat-46-estimate.txt; cp data/leg-larochelle-60nm.json godot/data/
ls -la godot/data
