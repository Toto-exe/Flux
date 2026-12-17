#!/bin/bash
# Rimuove il permesso aggiunto da abilita-energia.command.
sudo rm -f /etc/sudoers.d/batteriasana && echo "Permesso rimosso."
