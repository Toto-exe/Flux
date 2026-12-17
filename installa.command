#!/bin/bash
# Compila e installa Flux in Applicazioni (serve Xcode).
set -euo pipefail
cd "$(dirname "$0")"
xcodebuild -project Flux.xcodeproj -target Flux -configuration Release SYMROOT="$PWD/build" OBJROOT="$PWD/build/obj" CURRENT_PROJECT_VERSION="$(date +%Y%m%d%H%M%S)" build -quiet
# Se l'account non può scrivere in Applicazioni, uso quella personale.
DEST="/Applications"
[ -w "$DEST" ] || DEST="$HOME/Applications"
mkdir -p "$DEST"
pkill -ix flux || true
pkill -x BatteriaSana || true
# Chiude il widget, altrimenti macOS continua a mostrare la grafica precedente.
pkill -x FluxWidget || true
pkill -x BatteriaWidget || true
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
# Le copie in altri posti o col vecchio nome vanno nel Cestino e spariscono da macOS.
for OLD in "/Applications/BatteriaSana.app" "$HOME/Applications/BatteriaSana.app" "$HOME/Applications/Flux.app"; do
  [ -d "$OLD" ] && [ "$OLD" != "$DEST/Flux.app" ] || continue
  MOVED="$HOME/.Trash/$(basename "$OLD" .app) vecchia $(date +%s).app"
  "$LSREGISTER" -u "$OLD" || true
  mv "$OLD" "$MOVED" && "$LSREGISTER" -u "$MOVED" || true
  defaults delete it.locale.batteriasana avvioImpostato 2>/dev/null || true   # rimetto l'avvio al login
done
rm -rf "$DEST/Flux.app"
ditto build/Release/Flux.app "$DEST/Flux.app"
# Tolgo la copia di compilazione: registrava il widget una seconda volta.
"$LSREGISTER" -u "$PWD/build/Release/Flux.app" || true
rm -rf "$PWD/build/Release/Flux.app" "$PWD/build/Release/FluxWidget.appex"
"$LSREGISTER" -f "$DEST/Flux.app"
open "$DEST/Flux.app"
echo "Fatto: Flux è in $DEST. Widget: clic destro sulla scrivania > Modifica widget > Flux."
