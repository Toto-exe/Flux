#!/bin/bash
# Permette a Flux di cambiare SOLO la modalità energia senza chiedere la password.
# Autorizza solo: la modalità energia e lo spegnimento schermo a batteria (3 minuti o il valore di prima).
set -euo pipefail
ME="$(id -un)"
[[ "$ME" =~ ^[A-Za-z0-9._-]+$ && "$ME" != root ]] || { echo "Avvialo senza sudo."; exit 1; }
TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT
for s in b c; do for m in 0 1 2; do
  echo "$ME ALL=(root) NOPASSWD: /usr/bin/pmset -$s powermode $m" >> "$TMP"
done; done
NOTE="$HOME/Library/Application Support/BatteriaSana/schermo.txt"
# Il valore di partenza si salva la prima volta, per poterlo ripristinare.
if [[ -f "$NOTE" ]]; then ORIG="$(cat "$NOTE")"; else
  ORIG="$(pmset -g custom | awk '/^Battery Power/{b=1} /^AC Power/{b=0} b && $1=="displaysleep"{print $2}')"
fi
[[ "$ORIG" =~ ^[0-9]+$ ]] || { echo "Non riesco a leggere la durata dello schermo."; exit 1; }
for m in 3 "$ORIG"; do
  echo "$ME ALL=(root) NOPASSWD: /usr/bin/pmset -b displaysleep $m" >> "$TMP"
done
echo "Sto per aggiungere queste regole:"; cat "$TMP"
echo "Inserisci la password del Mac (non si vede mentre scrivi)."
sudo visudo -cf "$TMP"
sudo install -o root -g wheel -m 440 "$TMP" /etc/sudoers.d/batteriasana
mkdir -p "$(dirname "$NOTE")"; echo "$ORIG" > "$NOTE"
echo "Fatto. Puoi chiudere questa finestra."
