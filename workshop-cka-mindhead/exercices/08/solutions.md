# Solutions — Section 08 : Exploitation au quotidien

---

## Exercice 1 — Diagnostiquer comme le matin

```bash
# 1. Pods en souffrance, sur tout le cluster
kubectl get pods -A -o wide | grep -vE 'Running|Completed'
#   Pending / ContainerCreating → Workload ou Node (scheduling, volume)
#   CrashLoopBackOff / Error     → Pod (appli)
#   Unknown / NodeLost           → Node

# 2. Cause d'un pod en échec
kubectl -n <ns> describe pod <pod> | sed -n '/Events/,$p'
kubectl -n <ns> logs <pod> --previous --tail=50

# 3. Santé infra
kubectl top nodes 2>/dev/null || kubectl describe nodes | grep -A5 'Allocated resources'
kubectl get nodes -o wide
sudo kubeadm certs check-expiration        # sur le master (lecture)
```

**Réponse compréhension** : sur un `CrashLoopBackOff`, le conteneur visible vient de redémarrer
(souvent encore vide ou déjà reparti). `--previous` lit l'instance **qui a planté**, donc le vrai
message d'erreur / la stacktrace.

---

## Exercice 2 — Rédiger un mini-runbook

Exemple de fiche attendue (incident OpenBao re-sealed) :

```
Symptôme : applis homol-dev ne démarrent plus après reboot ; ExternalSecret en erreur.
Niveau   : Plateforme (secrets).
Commandes:
  kubectl -n openbao exec -it <bao-pod> -- bao status            # Sealed: true ?
  kubectl -n openbao exec -it <bao-pod> -- bao operator unseal   # x seuil
  kubectl -n homol-dev describe externalsecret postgres          # resync OK ?
Piège    : recréer le Secret k8s à la main (réécrasé) au lieu d'unseal la SOURCE.
```

Exemple (perte du master) :

```
Symptôme : kubectl timeout sur 6443 ; ArgoCD ne sync plus ; mais les applis répondent encore.
Niveau   : Cluster (control plane).
Commandes (SSH master):
  crictl ps | grep apiserver
  journalctl -u kubelet -n 50
  ls /etc/kubernetes/manifests/
Piège    : paniquer et toucher aux workloads — ils tournent ; la priorité est apiserver/etcd.
```

**Réponse compréhension** : état hors de Kubernetes selon l'incident —
- Longhorn/iSCSI → **session iSCSI** sur l'OS du nœud (`iscsiadm -m session`).
- OpenBao → **seal** (clé maître en mémoire, perdue au restart).
- Certs kubeadm → fichiers `/etc/kubernetes/pki/`.
- Calico → **mode d'encapsulation** de l'IPPool (VXLAN/IPIP).

---

## Exercice 3 (BONUS) — Provoquer et lire un CrashLoop

```bash
kubectl -n workshop-<prenom> apply -f manifests/crashloop-demo.yaml
kubectl -n workshop-<prenom> get pod crashloop-demo -w        # CrashLoopBackOff
kubectl -n workshop-<prenom> describe pod crashloop-demo | sed -n '/State/,/Events/p'
kubectl -n workshop-<prenom> logs crashloop-demo --previous

# Corriger : remplacer la commande qui exit 1 par un sleep, puis :
kubectl -n workshop-<prenom> apply -f manifests/crashloop-demo.yaml
kubectl -n workshop-<prenom> get pod crashloop-demo            # Running
```

**Réponse compréhension** : `RestartCount` montre **combien de fois** le pod a redémarré (donc
depuis combien de temps il souffre), et le `BackOff` à délai **croissant** (10s, 20s, 40s…
jusqu'à 5 min) indique que Kubernetes **espace** ses tentatives — signe d'un échec **persistant**,
pas d'un hoquet ponctuel.
