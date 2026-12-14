#!/bin/bash
# Esporta il gioco (Godot web) in build/web.
# Uso: tools/costruisci_web.sh [comando godot]
set -e
cd "$(dirname "$0")/.."
GODOT=${1:-godot}
rm -rf build/web
mkdir -p build/web
touch build/.gdignore
$GODOT --headless --path . --import >/dev/null 2>&1 || true
$GODOT --headless --path . --export-release "Web" build/web/index.html
test -f build/web/index.pck
V=$(date -u +%Y%m%d%H%M)
sed -i "s/__VERSIONE__/$V/g" build/web/index.html
# pagine e risorse del telefono
cp web/telefono.html build/web/
cp -r web/js web/css web/font build/web/
sed -i "s/__VERSIONE__/$V/g" build/web/telefono.html
sed -i "s#js/telefono.js#js/telefono.js?v=$V#; s#css/telefono.css#css/telefono.css?v=$V#" build/web/telefono.html
mkdir -p build/web/ritratti build/web/icone build/web/carte build/web/ferite
cp assets/ferite/*.webp build/web/ferite/
cp assets/ritratti/*.webp build/web/ritratti/
cp assets/icone/*.png build/web/icone/
cp assets/tts/*.* build/web/carte/ 2>/dev/null || true
rm -f build/web/carte/*.import build/web/ritratti/*.import
touch build/web/.nojekyll
echo "Pronto in build/web"
