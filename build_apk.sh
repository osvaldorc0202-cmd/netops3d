#!/usr/bin/env bash
# Compilación local (necesitas Godot 4.3 + plantillas de exportación + Android SDK + JDK 17 configurados en el editor).
set -e
mkdir -p build
godot --headless --import || true
godot --headless --export-debug "Android" build/NetOps3D.apk
echo "Listo: build/NetOps3D.apk"
