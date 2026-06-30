#!/usr/bin/env bash
# Crée les namespaces + le RBAC du workshop.
# À lancer avec TON kubeconfig admin (cluster-admin).
#
#   ./10-namespaces-and-rbac.sh
#
# Idempotent : relançable sans casse (apply partout).
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
source ./participants.env

echo "== Groupe RBAC : $GROUP =="
echo "== Participants : ${PARTICIPANTS[*]} =="

# ── 1) Par participant : namespace + Role d'écriture LOCAL + RoleBinding ──────
for P in "${PARTICIPANTS[@]}"; do
  NS="workshop-$P"
  USER="workshop-$P"   # = CN du certificat (voir 20-gen-certs.sh)
  echo "--- $NS (user=$USER) ---"

  kubectl create namespace "$NS" --dry-run=client -o yaml | kubectl apply -f -

  kubectl apply -f - <<EOF
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: workshop-editor
  namespace: $NS
rules:
  - apiGroups: ["", "apps", "batch", "networking.k8s.io"]
    resources:
      ["pods", "pods/log", "services", "configmaps", "secrets",
       "deployments", "replicasets", "statefulsets", "jobs", "cronjobs", "ingresses"]
    verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: workshop-editor-binding
  namespace: $NS
subjects:
  - kind: User
    name: "$USER"
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: Role
  name: workshop-editor
  apiGroup: rbac.authorization.k8s.io
EOF
done

# ── 2) UNE SEULE FOIS : lecture cluster-wide pour tout le groupe ──────────────
# ⚠️ get/list/watch sur "*" inclut la lecture des Secrets de TOUT le cluster
#    (openbao, registry, etc.). OK sur ce dev/staging d'après la DAT ; si tu veux
#    durcir, retire "secrets" et passe par une liste de ressources explicite.
echo "--- ClusterRole + ClusterRoleBinding (lecture cluster-wide) ---"
kubectl apply -f - <<EOF
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: workshop-reader
rules:
  - apiGroups: ["*"]
    resources: ["*"]
    verbs: ["get", "list", "watch"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: workshop-reader-binding
subjects:
  - kind: Group
    name: "$GROUP"
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: workshop-reader
  apiGroup: rbac.authorization.k8s.io
EOF

echo "OK. Namespaces + RBAC en place."
