#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
blender -b build/Racer.blend --python-exit-code 1 -P tools/export_shadow_mesh.py -- "$work/geometry.bin"
g++ -std=c++17 -O3 -fopenmp tools/bake_shadow.cpp -o "$work/bake"
"$work/bake" "$work/geometry.bin" "$work/atlas.ppm"
ffmpeg -v error -y -i "$work/atlas.ppm" -frames:v 1 -pix_fmt rgb24 -update 1 DriftRush/art/occlusion.png
