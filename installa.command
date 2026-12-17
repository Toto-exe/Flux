#!/bin/bash
# Compila e installa Flux in ~/Applications (serve Xcode).
set -euo pipefail
cd "$(dirname "$0")"
xcodebuild -project BatteriaSana.xcodeproj -target BatteriaSana -configuration Release SYMROOT="$PWD/build" OBJROOT="$PWD/build/obj" CURRENT_PROJECT_VERSION="$(date +%Y%m%d%H%M%S)" build -quiet
mkdir -p "$HOME/Applications"
pkill -ix flux || true
pkill -x BatteriaSana || true
# Chiude il vecchio widget, altrimenti macOS continua a mostrare la grafica precedente.
pkill -x BatteriaWidget || true
rm -rf "$HOME/Applications/Flux.app"
ditto build/Release/Flux.app "$HOME/Applications/Flux.app"
# Tolgo la copia di compilazione: registrava il widget una seconda volta.
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
"$LSREGISTER" -u "$PWD/build/Release/Flux.app" || true
# La vecchia copia col nome precedente va nel Cestino.
OLD="$HOME/Applications/BatteriaSana.app"
if [ -d "$OLD" ]; then
  "$LSREGISTER" -u "$OLD" || true
  mv "$OLD" "$HOME/.Trash/BatteriaSana vecchia $(date +%s).app" || true
  defaults delete it.locale.batteriasana avvioImpostato 2>/dev/null || true   # rimetto l'avvio al login
fi
rm -rf "$PWD/build/Release/Flux.app" "$PWD/build/Release/BatteriaWidget.appex"
"$LSREGISTER" -f "$HOME/Applications/Flux.app"
open "$HOME/Applications/Flux.app"
echo "Fatto. Ora: clic destro sulla scrivania > Modifica widget > Flux."
