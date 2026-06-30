# Solutions — Section 03 : Réseau, exposition & stockage

---

## Exercice 1 — Descendre la chaîne d'exposition

```bash
# 1. L'Ingress et sa cible
kubectl get ingress -A | grep homologation
kubectl -n homol-dev describe ingress homologation     # host, backend service, port

# 2. Le Service cible et ses endpoints
kubectl -n homol-dev get svc
kubectl -n homol-dev get endpoints <svc-cible>         # vide = 502 garanti

# 3. Les pods derrière
kubectl -n homol-dev get pods -l <selecteur-du-svc> -o wide
kubectl -n homol-dev get pods -o wide                  # comparer Ready

# 4. L'IP externe de l'ingress + pool MetalLB
kubectl -n ingress-nginx get svc                       # EXTERNAL-IP
kubectl get ipaddresspool -n metallb-system -o yaml    # le pool d'où elle vient
```

**Réponse compréhension** :

| Erreur | Première couche à regarder |
|--------|----------------------------|
| `502 Bad Gateway` | **Endpoints du Service** (backend down / sélecteur) |
| `404 Not Found` | **Règle Ingress** (host/path absent ou mal écrit) |
| connexion refusée / timeout | **DNS** puis **IP MetalLB / ingress-nginx** (en amont) |

---

## Exercice 2 — Auditer un volume Longhorn

```bash
# 1. PVC → Volume Longhorn
kubectl -n homol-dev get pvc
kubectl -n homol-dev get pvc <pvc> -o jsonpath='{.spec.volumeName}{"\n"}'
kubectl -n longhorn-system get volumes.longhorn.io | grep <pv>

# 2-3. Replicas et répartition par nœud
kubectl -n longhorn-system get replicas.longhorn.io -o wide | grep <volume>
# Regarder la colonne NODE : combien de nœuds DISTINCTS ?
```

**Réponse compréhension** : « 3 replicas » compte les copies, pas les **nœuds**. Si les 3 sont
sur le même nœud (anti-affinité non respectée, ou un seul nœud schedulable au moment de la
création), la perte de ce nœud perd le volume. Il faut regarder la **répartition par nœud** des
replicas (et le réglage `Replica Node Level Soft Anti-Affinity` de Longhorn), pas seulement
`numberOfReplicas`.

> Rappel incident : sessions iSCSI orphelines après crash → volume `faulted`/`attaching`. Vérif
> côté OS du nœud : `sudo iscsiadm -m session`, `journalctl -u iscsid`. (Démo animateur.)

---

## Exercice 3 (BONUS) — Exposer un service dans ton bac-à-sable

```bash
kubectl -n workshop-<prenom> apply -f manifests/demo-backend.yaml
kubectl -n workshop-<prenom> get endpoints demo-backend     # doit être non vide

# Tester depuis un pod éphémère (image du registre privé → imagePullSecrets requis ;
# --overrides minimal qui FUSIONNE le secret sans écraser le conteneur/commande générés)
kubectl -n workshop-<prenom> run curl --rm -it --restart=Never \
  --image=registry.headmind.com/.../curl:latest \
  --overrides='{"spec":{"imagePullSecrets":[{"name":"registry-pull-secret"}]}}' -- \
  curl -s demo-backend.workshop-<prenom>.svc.cluster.local
```

**Réponse compréhension** : un Service sélectionne ses endpoints par **labels** ET n'ajoute un
pod aux endpoints que s'il est **`Ready`** (readinessProbe verte). Donc 0 endpoint si : les
labels du pod ne correspondent pas au `selector` du Service, **ou** le pod n'a pas encore passé
sa readinessProbe. C'est exactement la cause d'un `502` en prod.
