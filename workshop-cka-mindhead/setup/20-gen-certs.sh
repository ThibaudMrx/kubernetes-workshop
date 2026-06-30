#!/usr/bin/env bash
# Génère, pour chaque participant, un certificat client signé par la CA du cluster
# (via l'API CertificateSigningRequest) + un kubeconfig autoportant prêt à distribuer.
#
#   ./20-gen-certs.sh
#
# Pré-requis : TON kubeconfig admin courant pointe sur le bon cluster,
#              openssl + kubectl dans le PATH.
# Sortie     : ./kubeconfigs/kubeconfig-<prenom>.yaml  (un par participant)
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
source ./participants.env

CERT_DAYS="${CERT_DAYS:-180}"        # validité du cert participant (≈ 6 mois)
                                     # plafonné par --cluster-signing-duration (défaut 1 an)
OUTDIR="./kubeconfigs"
mkdir -p "$OUTDIR"

# base64 sans retour à la ligne : GNU = -w0, BSD/macOS = | tr -d '\n'
b64() { base64 -w0 2>/dev/null || base64 | tr -d '\n'; }

# ── Infos cluster extraites de TON kubeconfig admin courant ──────────────────
CTX="$(kubectl config current-context)"
CLUSTER="$(kubectl config view -o jsonpath="{.contexts[?(@.name=='$CTX')].context.cluster}")"
SERVER="$(kubectl config view -o jsonpath="{.clusters[?(@.name=='$CLUSTER')].cluster.server}")"
CA_DATA="$(kubectl config view --raw -o jsonpath="{.clusters[?(@.name=='$CLUSTER')].cluster.certificate-authority-data}")"

if [[ -z "$CA_DATA" ]]; then
  # CA stockée en fichier plutôt qu'inline → on la lit et on l'encode
  CA_FILE="$(kubectl config view --raw -o jsonpath="{.clusters[?(@.name=='$CLUSTER')].cluster.certificate-authority}")"
  if [[ -n "$CA_FILE" && -f "$CA_FILE" ]]; then
    CA_DATA="$(b64 < "$CA_FILE")"
  else
    echo "ERREUR : impossible de trouver la CA du cluster dans le kubeconfig courant." >&2
    echo "Renseigne CA_DATA (base64 du ca.crt) à la main et relance." >&2
    exit 1
  fi
fi

echo "Cluster : $CLUSTER"
echo "Server  : $SERVER"
echo

for P in "${PARTICIPANTS[@]}"; do
  USER="workshop-$P"        # CN du cert (doit matcher le RoleBinding du script 10)
  NS="workshop-$P"
  CSR_NAME="workshop-csr-$P"
  echo "=== $P  (CN=$USER, O=$GROUP) ==="

  WORK="$(mktemp -d)"
  KEY="$WORK/$P.key"
  CSR="$WORK/$P.csr"

  # 1) clé privée + demande de signature (CN = identité, O = groupe)
  openssl genrsa -out "$KEY" 2048 >/dev/null 2>&1
  # MSYS2_ARG_CONV_EXCL='/CN=' : sous Git Bash (Windows), exclut SEULEMENT le -subj
  # de la conversion de chemin (sinon "/CN=..." devient "C:/Program Files/Git/CN=...").
  # Les chemins de fichiers (/tmp/...) restent convertis normalement. Inerte sur Linux.
  MSYS2_ARG_CONV_EXCL='/CN=' openssl req -new -key "$KEY" -out "$CSR" -subj "/CN=$USER/O=$GROUP"

  # 2) objet CertificateSigningRequest dans le cluster
  kubectl delete csr "$CSR_NAME" --ignore-not-found >/dev/null 2>&1 || true
  kubectl apply -f - <<EOF
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata:
  name: $CSR_NAME
spec:
  request: $(b64 < "$CSR")
  signerName: kubernetes.io/kube-apiserver-client
  expirationSeconds: $(( CERT_DAYS * 24 * 3600 ))
  usages: ["client auth"]
EOF

  # 3) approbation (tu es cluster-admin)
  kubectl certificate approve "$CSR_NAME"

  # 4) récupération du cert signé (déjà en base64 dans .status.certificate)
  CRT_DATA=""
  for _ in $(seq 1 15); do
    CRT_DATA="$(kubectl get csr "$CSR_NAME" -o jsonpath='{.status.certificate}')"
    [[ -n "$CRT_DATA" ]] && break
    sleep 1
  done
  if [[ -z "$CRT_DATA" ]]; then
    echo "ERREUR : certificat non émis pour $P (CSR=$CSR_NAME)." >&2
    exit 1
  fi

  # 5) kubeconfig autoportant (CA + cert + clé embarqués → un seul fichier à donner)
  KC="$OUTDIR/kubeconfig-$P.yaml"
  cat > "$KC" <<EOF
apiVersion: v1
kind: Config
clusters:
- name: $CLUSTER
  cluster:
    server: $SERVER
    certificate-authority-data: $CA_DATA
users:
- name: $USER
  user:
    client-certificate-data: $CRT_DATA
    client-key-data: $(b64 < "$KEY")
contexts:
- name: $NS
  context:
    cluster: $CLUSTER
    namespace: $NS
    user: $USER
current-context: $NS
EOF

  # ménage : on garde le kubeconfig, on jette le reste
  kubectl delete csr "$CSR_NAME" >/dev/null 2>&1 || true
  rm -rf "$WORK"
  echo "→ $KC"
  echo
done

echo "Terminé. Distribue chaque $OUTDIR/kubeconfig-<prenom>.yaml à son participant"
echo "(ex. KUBECONFIG=./kubeconfig-yacine.yaml kubectl auth can-i --list)."
