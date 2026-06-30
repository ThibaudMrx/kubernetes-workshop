#!/usr/bin/env bash
# Vérifie que chaque participant a les bons droits (et PAS plus).
# Utilise --as / --as-group : pas besoin des kubeconfig participants pour tester.
#
#   ./30-verify.sh
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
source ./participants.env

fail=0
check() { # attendu, réel, libellé
  if [[ "$2" == "$1" ]]; then printf '  ✅ %-55s %s\n' "$3" "$2"
  else printf '  ❌ %-55s attendu=%s réel=%s\n' "$3" "$1" "$2"; fail=1; fi
}

for P in "${PARTICIPANTS[@]}"; do
  USER="workshop-$P"; NS="workshop-$P"
  echo "=== $USER ==="

  # Écriture autorisée dans SON namespace
  check yes "$(kubectl auth can-i create pods --as="$USER" --as-group="$GROUP" -n "$NS")" \
        "create pod dans $NS"

  # Écriture INTERDITE ailleurs (ex. namespace applicatif)
  check no "$(kubectl auth can-i create pods --as="$USER" --as-group="$GROUP" -n homol-dev)" \
        "create pod dans homol-dev (doit être no)"

  # Lecture autorisée cluster-wide
  check yes "$(kubectl auth can-i get pods --as="$USER" --as-group="$GROUP" -n homol-dev)" \
        "get pod dans homol-dev (lecture)"
  check yes "$(kubectl auth can-i get pods --as="$USER" --as-group="$GROUP" --all-namespaces)" \
        "get pods --all-namespaces (lecture)"

  echo
done

if [[ "$fail" == 0 ]]; then echo "Tout est conforme. ✅"; else echo "Des écarts détectés. ❌"; exit 1; fi
